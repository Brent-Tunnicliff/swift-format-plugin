// Copyright © 2026 Brent Tunnicliff <brent@tunnicliff.dev>

import Foundation
import Testing
@testable import LintBuildPluginCore

#if os(WASI)
    // WASM does not support writing to disk, but its not an issue as we don't expect WASM to be building a project.
    let disableIntegrationTest = true
#else
    let disableIntegrationTest = false
#endif

struct BuildCommandFactoryTests {
    private let mockFileManager = MockFileManager()

    /// General high level comparison of whole buildLintCommand response.
    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandEquals() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let executable = URL.defaultExecutable
        let pluginWorkDirectory = URL.defaultPluginWorkDirectory

        let expectedResult = CommandBuilder.Configuration(
            displayName: """
                Linting the source code: /path/to/tool format lint --parallel \
                /path/to/file/one.swift /path/to/file/two.swift
                """,
            executable: executable,
            arguments: [
                "format",
                "lint",
                "--parallel",
                "/path/to/file/one.swift",
                "/path/to/file/two.swift",
            ],
            environment: [:],
            inputFiles: [
                .defaultFile(name: "one.swift"),
                .defaultFile(name: "two.swift"),
            ],
            outputFiles: [
                pluginWorkDirectory.appending(path: "lint.stamp")
            ]
        )

        let command = try commandBuilder.buildLintCommand(
            executable: executable,
            pluginWorkDirectory: pluginWorkDirectory,
            files: .defaultFiles,
            environmentVariables: .defaultEnvironmentVariables
        ).configurationValue

        #expect(command == expectedResult)
    }

    @Test(arguments: [
        ["/not/a/swift/file"],
        [],
    ])
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandReturnsNoSwiftFilesToLintResultWhenNoSwiftFiles(inputFiles: [String]) throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let result = try commandBuilder.buildLintCommand(
            executable: .defaultExecutable,
            pluginWorkDirectory: .defaultPluginWorkDirectory,
            files: inputFiles.map {
                URL(fileURLWithPath: $0)
            },
            environmentVariables: .defaultEnvironmentVariables
        )

        #expect(result == .noSwiftFilesToLint)
    }

    @Test(
        arguments: [
            (
                executable: "/path/to/tool",
                files: [
                    "/path/to/file/one.swift",
                    "/path/to/file/two.swift",
                    // non-swift files are ignored.
                    "/path/to/file/three",
                ],
                expectedResult: """
                Linting the source code: /path/to/tool format lint --parallel \
                /path/to/file/one.swift /path/to/file/two.swift
                """
            ),
            (
                executable: "lotsa_files",
                files: (1...100).map { "file_\($0).swift" },
                expectedResult: """
                Linting the source code: lotsa_files format lint --parallel \
                \((1...100).map { "file_\($0).swift" }.joined(separator: " "))
                """
            ),
        ] as [(executable: String, files: [String], expectedResult: String)]
    )
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandDisplayName(executable: String, files: [String], expectedResult: String) throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let executable = URL(fileURLWithPath: executable)
        let files = try files.map {
            try #require(URL(string: $0))
        }

        let command = try #require(
            try commandBuilder.buildLintCommand(
                executable: executable,
                pluginWorkDirectory: .defaultPluginWorkDirectory,
                files: files,
                environmentVariables: .defaultEnvironmentVariables
            ).configurationValue
        )

        #expect(command.displayName == expectedResult)
    }

    /// Expect the command to use the same executable as passed in.
    @Test(arguments: [
        "/path/to/tool",
        "hello",
    ])
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandExecutable(_ argument: String) throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let executable = URL(fileURLWithPath: argument)
        let command = try #require(
            try commandBuilder.buildLintCommand(
                executable: executable,
                pluginWorkDirectory: .defaultPluginWorkDirectory,
                files: .defaultFiles,
                environmentVariables: .defaultEnvironmentVariables
            ).configurationValue
        )

        #expect(command.executable == executable)
    }

    @Test(
        arguments: [
            (
                inputFiles: [
                    "/path/to/file/one.swift",
                    "/path/to/file/two.swift",
                    // non-swift files are ignored.
                    "/path/to/file/three",
                ],
                expectedFiles: [
                    "/path/to/file/one.swift",
                    "/path/to/file/two.swift",
                ]
            ),
            (
                inputFiles: [
                    "john.swift",
                    "/path/matt.swift",
                ],
                expectedFiles: [
                    "john.swift",
                    "/path/matt.swift",
                ]
            ),
        ] as [(inputFiles: [String], expectedFiles: [String])]
    )
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandArguments(inputFiles: [String], expectedFiles: [String]) throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let files = try inputFiles.map {
            try #require(URL(string: $0))
        }
        let command = try #require(
            try commandBuilder.buildLintCommand(
                executable: .defaultExecutable,
                pluginWorkDirectory: .defaultPluginWorkDirectory,
                files: files,
                environmentVariables: .defaultEnvironmentVariables
            ).configurationValue
        )

        // We expect a series of common arguments, followed by the files to lint.
        let expectedResult: [String] = ["format", "lint", "--parallel"] + expectedFiles
        #expect(command.arguments == expectedResult)
    }

    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandEnvironmentIsEmpty() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let command = try #require(
            try commandBuilder.buildLintCommand(
                executable: .defaultExecutable,
                pluginWorkDirectory: .defaultPluginWorkDirectory,
                files: .defaultFiles,
                environmentVariables: .defaultEnvironmentVariables
            ).configurationValue
        )
        let expectedResult: [String: String] = [:]
        #expect(command.environment == expectedResult)
    }

    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandInputFilesOnlyContainSwiftFiles() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let command = try #require(
            try commandBuilder.buildLintCommand(
                executable: .defaultExecutable,
                pluginWorkDirectory: .defaultPluginWorkDirectory,
                files: [
                    .defaultFile(name: "one.swift"),
                    .defaultFile(name: "two.swift"),
                    .defaultFile(name: "three"),
                ],
                environmentVariables: .defaultEnvironmentVariables
            ).configurationValue
        )

        // We expect the file `three` to be filtered out as it doesn't have a `swift` extension.
        let expectedResult: [URL] = [
            .defaultFile(name: "one.swift"),
            .defaultFile(name: "two.swift"),
        ]
        #expect(command.inputFiles == expectedResult)
    }

    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandOutputFilesContainsStampFile() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let command = try #require(
            try commandBuilder.buildLintCommand(
                executable: .defaultExecutable,
                pluginWorkDirectory: .defaultPluginWorkDirectory,
                files: .defaultFiles,
                environmentVariables: .defaultEnvironmentVariables
            ).configurationValue
        )

        let expectedResult: URL = .defaultPluginWorkDirectory.appending(path: "lint.stamp")
        #expect(command.outputFiles == [expectedResult])
    }

    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandOutputStampFileErrorFailsCommand() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let error = MockError()
        mockFileManager.writeError = error

        #expect(throws: error) {
            _ = try commandBuilder.buildLintCommand(
                executable: .defaultExecutable,
                pluginWorkDirectory: .defaultPluginWorkDirectory,
                files: .defaultFiles,
                environmentVariables: .defaultEnvironmentVariables
            )
        }
    }

    @Test(arguments: [
        (pluginWorkDirectory: "/path/to/directory", expectedStampFilePath: "/path/to/directory/lint.stamp"),
        (pluginWorkDirectory: "/path/to/other/directory", expectedStampFilePath: "/path/to/other/directory/lint.stamp"),
        (pluginWorkDirectory: "/", expectedStampFilePath: "/lint.stamp"),
    ])
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandGeneratesStampFile(pluginWorkDirectory: String, expectedStampFilePath: String) throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let pluginWorkDirectory = URL(fileURLWithPath: pluginWorkDirectory)
        _ = try commandBuilder.buildLintCommand(
            executable: .defaultExecutable,
            pluginWorkDirectory: pluginWorkDirectory,
            files: .defaultFiles,
            environmentVariables: .defaultEnvironmentVariables
        )

        // We expect only one write to happen
        #expect(mockFileManager.writeInputs.count == 1)

        let writeInputs = try #require(mockFileManager.writeInputs.first)

        // We expect the data we are writing to be empty, the file needs to exist but does not need any content.
        #expect(writeInputs.data.isEmpty == true)

        #expect(writeInputs.url.path(percentEncoded: false) == expectedStampFilePath)
    }

    /// Sanity integration check that we are actually writing to the stamp file to disk.
    @Test(.disabled(if: disableIntegrationTest))
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandGeneratesStampFileIntegrationTest() throws {
        let realCommandBuilder = CommandBuilder()
        let pluginWorkDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        _ = try realCommandBuilder.buildLintCommand(
            executable: .defaultExecutable,
            pluginWorkDirectory: pluginWorkDirectory,
            files: .defaultFiles,
            environmentVariables: .defaultEnvironmentVariables
        )

        let expectedStampFileLocation = pluginWorkDirectory.appending(path: "lint.stamp").path(percentEncoded: false)
        let fileManager = Foundation.FileManager.default
        #expect(fileManager.fileExists(atPath: expectedStampFileLocation) == true)
    }

    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandThrowsIfPluginWorkDirectoryNotFileURL() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let pluginWorkDirectory = try #require(URL(string: "https://www.google.com/"))
        let expectedError = CommandBuilder.Error.pluginWorkDirectoryNotFileURL(pluginWorkDirectory)

        #expect(throws: expectedError) {
            _ = try commandBuilder.buildLintCommand(
                executable: .defaultExecutable,
                pluginWorkDirectory: pluginWorkDirectory,
                files: .defaultFiles,
                environmentVariables: .defaultEnvironmentVariables
            )
        }
    }

    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandReturnsLintingNotEnabledResultWhenEnvironmentVariableNotSet() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let result = try commandBuilder.buildLintCommand(
            executable: .defaultExecutable,
            pluginWorkDirectory: .defaultPluginWorkDirectory,
            files: .defaultFiles,
            environmentVariables: [:]
        )

        #expect(result == .lintingNotEnabled(nil))
    }

    @Test
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildLintCommandReturnsLintingNotEnabledResultWhenEnvironmentVariableNotExpectedValue() throws {
        let commandBuilder = CommandBuilder(fileManager: mockFileManager)
        let result = try commandBuilder.buildLintCommand(
            executable: .defaultExecutable,
            pluginWorkDirectory: .defaultPluginWorkDirectory,
            files: .defaultFiles,
            environmentVariables: [CommandBuilder.enableLintingEnvironmentVariableName: "true"]
        )

        #expect(result == .lintingNotEnabled("true"))
    }

    @Test(
        arguments: [
            (
                result: .noSwiftFilesToLint,
                expectedMessage: "no swift files present to lint"
            ),
            (
                result: .lintingNotEnabled(nil),
                expectedMessage: "environment variable 'ENABLE_BUILD_LINTING' missing, set to '1' to enable linting"
            ),
            (
                result: .lintingNotEnabled("true"),
                expectedMessage: """
                environment variable 'ENABLE_BUILD_LINTING' set to unknown value 'true', set to '1' to enable linting
                """
            ),
            (
                result: .lintingNotEnabled("0"),
                expectedMessage: """
                environment variable 'ENABLE_BUILD_LINTING' set to unknown value '0', set to '1' to enable linting
                """
            ),
        ] as [(result: CommandBuilder.BuildCommandResult, expectedMessage: String)]
    )
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    func buildCommandResultMessage(result: CommandBuilder.BuildCommandResult, expectedMessage: String) {
        #expect(result.message == expectedMessage)
    }
}

// MARK: - Helpers

private final class MockFileManager: LintBuildPluginCore.FileManager {
    private(set) var writeInputs: [(data: Data, url: URL)] = []
    var writeError: (any Error)?

    func write(_ data: Data, to url: URL) throws {
        writeInputs.append((data, url))

        if let writeError {
            throw writeError
        }
    }
}

private struct MockError: Error, Equatable {}

extension URL {
    /// Default `executable` value for tests.
    fileprivate static var defaultExecutable: URL {
        URL(fileURLWithPath: "/path/to/tool")
    }

    /// Default `pluginWorkDirectory` value for tests.
    fileprivate static var defaultPluginWorkDirectory: URL {
        URL(fileURLWithPath: "/path/to/directory")
    }

    /// Default `file` value for tests.
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    fileprivate static func defaultFile(name: String) -> URL {
        URL(fileURLWithPath: "/path/to/file").appending(component: name)
    }
}

extension [URL] {
    /// Default `files` value for tests.
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    fileprivate static var defaultFiles: [URL] {
        [
            .defaultFile(name: "one.swift"),
            .defaultFile(name: "two.swift"),
            .defaultFile(name: "three"),
        ]
    }
}

extension [String: String] {
    /// Default `files` value for tests.
    @available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
    fileprivate static var defaultEnvironmentVariables: [String: String] {
        [CommandBuilder.enableLintingEnvironmentVariableName: CommandBuilder.enableLintingEnvironmentVariableValue]
    }
}
