# Pine

[![Swift 6](https://img.shields.io/badge/swift-6-orange.svg?style=flat)](https://github.com/apple/swift)
[![Platform](http://img.shields.io/badge/platform-macOS%2011%2B-red.svg?style=flat)](https://developer.apple.com/macos/)
[![Apple Silicon](https://img.shields.io/badge/apple%20silicon-native-blue.svg?style=flat)](https://support.apple.com/en-us/116943)
[`简体中文`](./README_zh.md)

<p align="center">
  <img src="./Pine/Assets.xcassets/AppIcon.appiconset/pine-512@1x.png" width="150">
</p>


Pine is a lightweight macOS markdown editor.

It is a [document based application](https://developer.apple.com/document-based-apps), and aims to follow Apple's [Human Interface Guidelines](https://developer.apple.com/macos/human-interface-guidelines)

### About this fork

This is a modernized fork of [lukakerr/pine](https://github.com/lukakerr/pine) that runs natively on Apple Silicon — no Rosetta required:

- Dependencies moved from CocoaPods (vendored, unmaintained forks) to Swift Package Manager, using [apple/swift-cmark](https://github.com/apple/swift-cmark) for markdown and [raspu/Highlightr](https://github.com/raspu/Highlightr) for syntax highlighting
- The GitHub-style `:emoji:`, `@mention` and `[[wikilink]]` extensions are reimplemented in Swift on top of cmark-gfm
- Migrated to Swift 6 language mode with strict concurrency checking
- Deployment target raised to macOS 11

All credit for Pine itself goes to [Luka Kerr](https://github.com/lukakerr) and the original contributors.

### Installing

There are no prebuilt releases of this fork — build it from source (see below), then copy `Pine.app` to `/Applications`.

The original project's Homebrew formula (`brew install lukakerr/things/pine`) installs the old Intel-only build and is not recommended on Apple Silicon.

### Uninstalling

```bash
$ rm -r /Applications/Pine.app ~/Library/Caches/io.github.lukakerr.pine
```

### Building

Requires Xcode on macOS 11 or later. Dependencies are fetched automatically by Swift Package Manager on first build.

**Make**

```bash
$ git clone https://github.com/CaliLuke/Pine.git
$ cd Pine
$ make
```

**Xcode**

```bash
$ git clone https://github.com/CaliLuke/Pine.git
$ cd Pine
$ open Pine.xcworkspace
```

### Testing

**Make**

```bash
$ make test
```

**Xcode**

Hit <kbd>⌘</kbd> <kbd>U</kbd>

### Features

- Themeable
- Math support (LaTeX subset)
- GitHub Flavored Markdown
- GitHub Emoji support
- LaTeX, Markdown and HTML autocomplete
- Local image support
- Toggleable split view (horizontal and vertical split)
- Full screen support
- Tab support
- Folder support
- Ability to create custom `.css` themes
- Ability to share `.md` files
- Syntax highlighting for source and preview
- Autosaving
- Version control and history recovery
- Markdown shortcuts (keyboard and Touch Bar shortcuts)
- Auto pair markdown tags
- Enable/disable markdown extensions
- Custom font
- Word count

### Screenshots

<p align="center">
  <img src="https://i.imgur.com/vxAaNeX.png">
  <img src="https://i.imgur.com/5LQ1Ll4.png">
</p>
