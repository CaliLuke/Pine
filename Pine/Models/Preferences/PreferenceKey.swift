//
//  PreferenceKey.swift
//  Pine
//
//  Created by Luka Kerr on 8/3/19.
//  Copyright © 2019 Luka Kerr. All rights reserved.
//

import Foundation

// Immutable once created; @unchecked because the compiler can't verify
// Sendable through the non-final class hierarchy
public class PreferenceKeys: @unchecked Sendable {
  fileprivate init() {}
}

public final class PreferenceKey<T: Sendable>: PreferenceKeys, @unchecked Sendable {

  public let key: String
  public let defaultValue: T

  public init(_ key: String, defaultValue: T) {
    self.key = key
    self.defaultValue = defaultValue
  }

}
