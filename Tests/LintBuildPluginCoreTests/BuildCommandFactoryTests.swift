// Copyright © 2026 Brent Tunnicliff <brent@tunnicliff.dev>

import Foundation
import Testing
@testable import LintBuildPluginCore

struct BuildCommandFactoryTests {
    private let commandBuilder: CommandBuilder
    private let mockFileManager = MockFileManager()

    init() {
        self.commandBuilder = CommandBuilder(fileManager: mockFileManager)
    }
}

// MARK: - Tests: buildLintCommand

extension BuildCommandFactoryTests {
    /// General high level comparison of whole buildLintCommand response.
    @Test
    func buildLintCommandEquals() throws {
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
    func buildLintCommandReturnsNoSwiftFilesToLintResultWhenNoSwiftFiles(inputFiles: [String]) throws {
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
    func buildLintCommandDisplayName(executable: String, files: [String], expectedResult: String) throws {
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
    func buildLintCommandExecutable(_ argument: String) throws {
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
    func buildLintCommandArguments(inputFiles: [String], expectedFiles: [String]) throws {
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
    func buildLintCommandEnvironmentIsEmpty() throws {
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
    func buildLintCommandInputFilesOnlyContainSwiftFiles() throws {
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
    func buildLintCommandOutputFilesContainsStampFile() throws {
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
    func buildLintCommandOutputStampFileErrorFailsCommand() throws {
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
    func buildLintCommandGeneratesStampFile(pluginWorkDirectory: String, expectedStampFilePath: String) throws {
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
    @Test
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
    func buildLintCommandThrowsIfPluginWorkDirectoryNotFileURL() throws {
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
    func buildLintCommandReturnsLintingNotEnabledResultWhenEnvironmentVariableNotSet() throws {
        let result = try commandBuilder.buildLintCommand(
            executable: .defaultExecutable,
            pluginWorkDirectory: .defaultPluginWorkDirectory,
            files: .defaultFiles,
            environmentVariables: [:]
        )

        #expect(result == .lintingNotEnabled(nil))
    }

    @Test
    func buildLintCommandReturnsLintingNotEnabledResultWhenEnvironmentVariableNotExpectedValue() throws {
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
                // maps missing value to "nil" in the message.
                expectedMessage: "environment variable 'ENABLE_BUILD_LINTING' not set to '1', value 'nil'"
            ),
            (
                result: .lintingNotEnabled("true"),
                expectedMessage: "environment variable 'ENABLE_BUILD_LINTING' not set to '1', value 'true'"
            ),
            (
                result: .lintingNotEnabled("0"),
                expectedMessage: "environment variable 'ENABLE_BUILD_LINTING' not set to '1', value '0'"
            ),
        ] as [(result: CommandBuilder.BuildCommandResult, expectedMessage: String)]
    )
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
    fileprivate static func defaultFile(name: String) -> URL {
        URL(fileURLWithPath: "/path/to/file").appending(component: name)
    }
}

extension [URL] {
    /// Default `files` value for tests.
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
    fileprivate static var defaultEnvironmentVariables: [String: String] {
        [CommandBuilder.enableLintingEnvironmentVariableName: CommandBuilder.enableLintingEnvironmentVariableValue]
    }
}
