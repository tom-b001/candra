import Foundation
import Testing

struct SpecLintTests {
    static let specsFolder = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appending(path: "CandraSpecs", directoryHint: .isDirectory)

    static var specFiles: [URL] {
        let files = FileManager.default.enumerator(at: specsFolder, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" }
        return files ?? []
    }

    @Test func thereAreSpecsToCheck() {
        #expect(!Self.specFiles.isEmpty, "no specs found in \(Self.specsFolder.path)")
    }

    @Test("Specs read as plain English", arguments: specFiles)
    func specReadsAsPlainEnglish(file: URL) throws {
        let source = try String(contentsOf: file, encoding: .utf8)
        let problems = SpecLint.problems(in: source, file: file.lastPathComponent)
        #expect(problems.isEmpty, "\(problems.joined(separator: "\n"))")
    }

    @Test func passesAPlainSpec() {
        let source = """
            import CandraDSL
            import Testing

            final class Specs {
                let (hex, you) = world()

                @Test("S1 example") func s1() async throws {
                    hex.hasNoMeetings()
                    try await you.openCandra()
                    you.seeNoMeetings()
                }
            }
            """
        #expect(SpecLint.problems(in: source) == [])
    }

    @Test(arguments: [
        ("import CandraCore", "imports CandraCore"),
        ("import CandraDriver", "imports CandraDriver"),
        ("#expect(a)", "#expect"),
        ("try #require(a)", "#require"),
        ("let x = a + b", "operator +"),
        ("f(a == b)", "operator =="),
        ("f(a < b)", "operator <"),
        ("for x in xs { f(x) }", "for loop"),
        ("while a { f() }", "while loop"),
        ("repeat { f() } while a", "repeat loop"),
        ("f(xs[0])", "subscript"),
        ("f(!a)", "operator !"),
        ("f(a ? b : c)", "ternary"),
        ("if a { f() }", "if"),
        ("guard a else { return }", "guard"),
        ("switch a { default: f() }", "switch"),
    ])
    func flags(source: String, problem: String) {
        let problems = SpecLint.problems(in: source)
        #expect(problems.contains { $0.contains(problem) }, "got \(problems)")
    }
}
