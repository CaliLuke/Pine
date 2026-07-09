//
//  Markdown.swift
//  Pine
//
//  Markdown parsing and rendering built on apple/swift-cmark (cmark-gfm).
//  Replaces the unmaintained cmark-gfm-swift fork. The fork's custom C
//  extensions (emoji, mention, wikilink) are reimplemented here as AST
//  transforms so they apply to HTML, LaTeX and XML output alike without
//  touching code blocks or code spans.
//

import Foundation
import cmark_gfm
import cmark_gfm_extensions

public struct MarkdownOption: OptionSet, Sendable {
  public let rawValue: Int32

  public init(rawValue: Int32) {
    self.rawValue = rawValue
  }

  public static let footnotes = MarkdownOption(rawValue: CMARK_OPT_FOOTNOTES)
}

public enum MarkdownExtension: CaseIterable, Sendable {
  case emoji, table, mention, checkbox, wikilink, autolink, strikethrough

  /// The cmark-gfm syntax extension implementing this extension natively,
  /// or nil when it is implemented as a Swift AST transform below
  var cmarkExtensionName: String? {
    switch self {
    case .table: return "table"
    case .autolink: return "autolink"
    case .strikethrough: return "strikethrough"
    case .checkbox: return "tasklist"
    case .emoji, .mention, .wikilink: return nil
    }
  }
}

/// A parsed markdown document that can be rendered to HTML, LaTeX or XML
public final class MarkdownDocument {
  private let root: UnsafeMutablePointer<cmark_node>
  private let options: Int32

  public init?(
    markdown: String,
    options: [MarkdownOption] = [],
    extensions: [MarkdownExtension] = []
  ) {
    cmark_gfm_core_extensions_ensure_registered()

    // CMARK_OPT_UNSAFE keeps raw inline HTML in the output, matching the
    // rendering behaviour Pine has always had for its preview
    let parseOptions = options.reduce(CMARK_OPT_DEFAULT | CMARK_OPT_UNSAFE) {
      $0 | $1.rawValue
    }

    guard let parser = cmark_parser_new(parseOptions) else { return nil }
    defer { cmark_parser_free(parser) }

    extensions
      .compactMap { $0.cmarkExtensionName }
      .compactMap { cmark_find_syntax_extension($0) }
      .forEach { cmark_parser_attach_syntax_extension(parser, $0) }

    cmark_parser_feed(parser, markdown, markdown.utf8.count)

    guard let document = cmark_parser_finish(parser) else { return nil }

    self.root = document
    self.options = parseOptions

    InlineTextTransformer(
      emoji: extensions.contains(.emoji),
      mentions: extensions.contains(.mention),
      wikilinks: extensions.contains(.wikilink)
    ).transform(document: document)
  }

  deinit {
    cmark_node_free(root)
  }

  public var html: String? {
    return render { cmark_render_html($0, options, nil) }
  }

  public var latex: String? {
    return render { cmark_render_latex($0, options, 80) }
  }

  public var xml: String? {
    return render { cmark_render_xml($0, options) }
  }

  private func render(
    _ renderer: (UnsafeMutablePointer<cmark_node>) -> UnsafeMutablePointer<CChar>?
  ) -> String? {
    guard let rendered = renderer(root) else { return nil }
    defer { free(rendered) }
    return String(cString: rendered)
  }
}

/// Rewrites text nodes in a parsed document to implement the emoji,
/// mention and wikilink extensions:
///
///   :smile:     becomes 😄
///   @username   becomes a link to the user's GitHub profile
///   [[page]]    becomes a link to "page"
private struct InlineTextTransformer {
  let emoji: Bool
  let mentions: Bool
  let wikilinks: Bool

  private enum Segment {
    case text(String)
    case link(url: String, label: String)
  }

  // A mention is alphanumerics/hyphens preceded by whitespace or the
  // start of the text, mirroring the old C extension's matching rules
  private static let mentionPattern = try! NSRegularExpression(
    pattern: #"(?:^|(?<=\s))@([A-Za-z0-9-]+)"#
  )

  private static let wikilinkPattern = try! NSRegularExpression(
    pattern: #"\[\[([^\[\]]+)\]\]"#
  )

  private static let emojiPattern = try! NSRegularExpression(
    pattern: #":([A-Za-z0-9_+-]+):"#
  )

  func transform(document: UnsafeMutablePointer<cmark_node>) {
    guard emoji || mentions || wikilinks else { return }
    guard let iterator = cmark_iter_new(document) else { return }
    defer { cmark_iter_free(iterator) }

    // Collect first, mutate after, so the tree isn't modified mid-iteration
    var textNodes: [UnsafeMutablePointer<cmark_node>] = []

    while cmark_iter_next(iterator) != CMARK_EVENT_DONE {
      guard let node = cmark_iter_get_node(iterator) else { continue }

      if cmark_node_get_type(node) == CMARK_NODE_TEXT {
        textNodes.append(node)
      }
    }

    textNodes.forEach { rewrite($0) }
  }

  private func rewrite(_ node: UnsafeMutablePointer<cmark_node>) {
    guard let literal = cmark_node_get_literal(node) else { return }

    let original = String(cString: literal)

    // Don't create links inside an existing link
    let insideLink = hasLinkAncestor(node)
    let segments = split(original, allowLinks: !insideLink)

    // Nothing matched: at most the text itself changed (emoji replacement)
    if segments.count == 1, case .text(let text) = segments[0] {
      if text != original {
        cmark_node_set_literal(node, text)
      }
      return
    }

    for segment in segments {
      let replacement: UnsafeMutablePointer<cmark_node>?

      switch segment {
      case .text(let text):
        replacement = cmark_node_new(CMARK_NODE_TEXT)
        cmark_node_set_literal(replacement, text)
      case .link(let url, let label):
        replacement = cmark_node_new(CMARK_NODE_LINK)
        cmark_node_set_url(replacement, url)
        let labelNode = cmark_node_new(CMARK_NODE_TEXT)
        cmark_node_set_literal(labelNode, label)
        cmark_node_append_child(replacement, labelNode)
      }

      cmark_node_insert_before(node, replacement)
    }

    cmark_node_unlink(node)
    cmark_node_free(node)
  }

  private func hasLinkAncestor(_ node: UnsafeMutablePointer<cmark_node>) -> Bool {
    var parent = cmark_node_parent(node)

    while let current = parent {
      if cmark_node_get_type(current) == CMARK_NODE_LINK {
        return true
      }
      parent = cmark_node_parent(current)
    }

    return false
  }

  /// Splits text into plain text and link segments, applying emoji
  /// replacement to all plain text along the way
  private func split(_ text: String, allowLinks: Bool) -> [Segment] {
    var matches: [(range: Range<String.Index>, url: String, label: String)] = []
    let fullRange = NSRange(text.startIndex..., in: text)

    if wikilinks && allowLinks {
      for match in Self.wikilinkPattern.matches(in: text, range: fullRange) {
        guard
          let range = Range(match.range, in: text),
          let target = Range(match.range(at: 1), in: text).map({ String(text[$0]) })
        else { continue }
        matches.append((range, target, target))
      }
    }

    if mentions && allowLinks {
      for match in Self.mentionPattern.matches(in: text, range: fullRange) {
        guard
          let range = Range(match.range, in: text),
          let login = Range(match.range(at: 1), in: text).map({ String(text[$0]) }),
          !matches.contains(where: { $0.range.overlaps(range) })
        else { continue }
        matches.append((range, "https://github.com/\(login)", "@\(login)"))
      }
    }

    matches.sort { $0.range.lowerBound < $1.range.lowerBound }

    var segments: [Segment] = []
    var cursor = text.startIndex

    for match in matches {
      if cursor < match.range.lowerBound {
        segments.append(.text(replaceEmoji(in: String(text[cursor..<match.range.lowerBound]))))
      }
      segments.append(.link(url: match.url, label: replaceEmoji(in: match.label)))
      cursor = match.range.upperBound
    }

    if cursor < text.endIndex || segments.isEmpty {
      segments.append(.text(replaceEmoji(in: String(text[cursor...]))))
    }

    return segments
  }

  /// Replaces :shortcode: occurrences with their emoji. Unknown
  /// shortcodes are left untouched.
  private func replaceEmoji(in text: String) -> String {
    guard emoji, text.contains(":") else { return text }

    var result = ""
    var cursor = text.startIndex

    let matches = Self.emojiPattern.matches(in: text, range: NSRange(text.startIndex..., in: text))

    for match in matches {
      guard
        let range = Range(match.range, in: text),
        range.lowerBound >= cursor,
        let keyRange = Range(match.range(at: 1), in: text),
        let replacement = emojiMap[String(text[keyRange])]
      else { continue }

      result += text[cursor..<range.lowerBound]
      result += replacement
      cursor = range.upperBound
    }

    result += text[cursor...]

    return result
  }
}
