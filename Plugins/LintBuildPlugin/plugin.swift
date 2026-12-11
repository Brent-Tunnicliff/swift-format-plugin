// Copyright © 2023 Brent Tunnicliff <brent@tunnicliff.dev>

import Foundation
import PackagePlugin

@main
struct LintBuildPlugin: BuildToolPlugin {
    private let commandBuilder = CommandBuilder()
    private let swift = "swift"

    /// Entry point for creating build commands for targets in Swift packages.
    func createBuildCommands(context: PluginContext, target: Target) async throws -> [Command] {
        [
            try lint(
                tool: context.tool(named: swift),
                pluginWorkDirectory: context.pluginWorkDirectoryURL,
                files: (target.sourceModule?.sourceFiles.map(\.url) ?? [])
                    + [context.package.directoryURL.appending(path: "Package.swift")]
            )
        ].compactMap { $0 }
    }
}

#if canImport(XcodeProjectPlugin)
    import XcodeProjectPlugin

    extension LintBuildPlugin: XcodeBuildToolPlugin {
        /// Entry point for creating build commands for targets in Xcode projects.
        func createBuildCommands(context: XcodePluginContext, target: XcodeTarget) throws -> [Command] {
            [
                try lint(
                    tool: context.tool(named: swift),
                    pluginWorkDirectory: context.pluginWorkDirectoryURL,
                    files: target.inputFiles.map(\.url)
                )
            ].compactMap { $0 }
        }
    }
#endif

extension LintBuildPlugin {
    private func lint(
        tool: PluginContext.Tool,
        pluginWorkDirectory: URL,
        files: [URL]
    ) throws -> Command? {
        let result = try commandBuilder.buildLintCommand(
            executable: tool.url,
            pluginWorkDirectory: pluginWorkDirectory,
            files: files,
            environmentVariables: ProcessInfo.processInfo.environment
        )

        guard let buildCommand = result.configurationValue?.asBuildCommand() else {
            Diagnostics.remark("Skipping linting: \(result.message)")
            return nil
        }

        Diagnostics.remark("Linting enabled for build")
        return buildCommand
    }
}

extension CommandBuilder.Configuration {
    fileprivate func asBuildCommand() -> Command {
        .buildCommand(
            displayName: displayName,
            executable: executable,
            arguments: arguments,
            environment: environment,
            inputFiles: inputFiles,
            outputFiles: outputFiles
        )
    }
}
