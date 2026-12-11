// Copyright © 2026 Brent Tunnicliff <brent@tunnicliff.dev>

import Foundation

/// Builder of commands.
///
/// This has been structured like this to make its logic testing.
/// Build plugins cannot have regular targets as dependencies, so created a symlink to this instead.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
struct CommandBuilder {
    static let enableLintingEnvironmentVariableName = "ENABLE_BUILD_LINTING"
    static let enableLintingEnvironmentVariableValue = "1"

    private let fileManager: any FileManager

    init() {
        self.init(fileManager: DefaultFileManager())
    }

    init(fileManager: any FileManager) {
        self.fileManager = fileManager
    }

    func buildLintCommand(
        executable: URL,
        pluginWorkDirectory: URL,
        files: [URL],
        environmentVariables: [String: String]
    ) throws -> BuildCommandResult {
        let enableLintingValue = environmentVariables[Self.enableLintingEnvironmentVariableName]
        guard enableLintingValue == Self.enableLintingEnvironmentVariableValue else {
            return .lintingNotEnabled(enableLintingValue)
        }

        let swiftFiles = files.filter { $0.pathExtension == "swift" }
        guard !swiftFiles.isEmpty else {
            return .noSwiftFilesToLint
        }

        guard pluginWorkDirectory.isFileURL else {
            throw Error.pluginWorkDirectoryNotFileURL(pluginWorkDirectory)
        }

        let arguments = ["format", "lint", "--parallel"] + swiftFiles.map { $0.path(percentEncoded: false) }

        let displayName = "Linting the source code: \(executable.relativePath) \(arguments.joined(separator: " "))"
        return .configuration(
            Configuration(
                displayName: displayName,
                executable: executable,
                arguments: arguments,
                environment: [:],
                inputFiles: swiftFiles,
                outputFiles: [try recordStamp(pluginWorkDirectory: pluginWorkDirectory)]
            )
        )
    }

    /// Create a stamp file for "outputFiles" as a hack so we only run when input files are edited.
    ///
    /// This is a hack because we need to declare both input and output files to only run when input files change.
    private func recordStamp(pluginWorkDirectory: URL) throws -> URL {
        let stamp = pluginWorkDirectory.appending(path: "lint.stamp")
        try fileManager.write(Data(), to: stamp)
        return stamp
    }
}

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension CommandBuilder {
    enum BuildCommandResult: Equatable {
        case configuration(Configuration)
        case noSwiftFilesToLint
        case lintingNotEnabled(String?)

        var message: String {
            switch self {
            case let .configuration(configuration):
                "configuration '\(configuration)'"
            case .noSwiftFilesToLint:
                "no swift files present to lint"
            case let .lintingNotEnabled(value):
                lintingNotEnabledMessage(value)
            }
        }

        var configurationValue: Configuration? {
            switch self {
            case let .configuration(configuration): configuration
            case .noSwiftFilesToLint, .lintingNotEnabled: nil
            }
        }

        private func lintingNotEnabledMessage(_ value: String?) -> String {
            let leadingMessage = "environment variable '\(CommandBuilder.enableLintingEnvironmentVariableName)'"
            let trailingMessage = "set to '\(CommandBuilder.enableLintingEnvironmentVariableValue)' to enable linting"

            let valuePartOfMessage = value.map {
                "set to unknown value '\($0)'"
            } ?? "missing"

            return "\(leadingMessage) \(valuePartOfMessage), \(trailingMessage)"
        }
    }

    /// Simple representation of `PackagePlugin.Command.buildCommand`.
    ///
    /// As a simple type we can easily test against it. Remains a 1-to-1 of `PackagePlugin.Command.buildCommand` so not much logic is required to map.
    struct Configuration: Equatable {
        let displayName: String
        let executable: URL
        let arguments: [String]
        let environment: [String: String]
        let inputFiles: [URL]
        let outputFiles: [URL]
    }

    enum Error: Swift.Error, CustomStringConvertible, Equatable {
        case pluginWorkDirectoryNotFileURL(URL)

        var description: String {
            switch self {
            case let .pluginWorkDirectoryNotFileURL(value):
                "pluginWorkDirectory not a file URL '\(value.absoluteString)'"
            }
        }
    }
}

protocol FileManager {
    func write(_ data: Data, to url: URL) throws
}

struct DefaultFileManager: FileManager {
    func write(_ data: Data, to url: URL) throws {
        try data.write(to: url)
    }
}
