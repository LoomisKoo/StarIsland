//
//  Logger.swift
//  StarIsland
//
//  Created by OpenAI on 2025/11/26.
//

import Foundation

enum LogCategory: String {
    case general = "GENERAL"
    case viewModel = "VIEW_MODEL"
    case service = "SERVICE"
    case ui = "UI"

    var tag: String { rawValue }
}

struct Logger {
    private static func log(_ level: String, message: String, category: LogCategory, error: Error?) {
        var output = "[\(level)] [\(category.tag)] \(message)"
        if let error {
            output += " | error: \(error.localizedDescription)"
        }
        print(output)
    }

    static func debug(_ message: String, category: LogCategory = .general) {
        log("DEBUG", message: message, category: category, error: nil)
    }

    static func info(_ message: String, category: LogCategory = .general) {
        log("INFO", message: message, category: category, error: nil)
    }

    static func warning(_ message: String, category: LogCategory = .general, error: Error? = nil) {
        log("WARN", message: message, category: category, error: error)
    }

    static func error(_ message: String, category: LogCategory = .general, error: Error? = nil) {
        log("ERROR", message: message, category: category, error: error)
    }
}






