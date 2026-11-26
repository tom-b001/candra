import Foundation
import SwiftParser
import SwiftSyntax

/// Finds what plain-English specs mustn't contain: assertions, operators, branches, loops,
/// subscripts and imports other than the DSL. Checks belong in the DSL, named in domain words.
struct SpecLint {
    static let allowedImports: Set<String> = ["CandraDSL", "Testing"]

    static func problems(in source: String, file: String = "spec") -> [String] {
        let tree = Parser.parse(source: source)
        let visitor = Visitor(converter: SourceLocationConverter(fileName: file, tree: tree))
        visitor.walk(tree)
        return visitor.problems
    }

    private final class Visitor: SyntaxVisitor {
        let converter: SourceLocationConverter
        var problems: [String] = []

        init(converter: SourceLocationConverter) {
            self.converter = converter
            super.init(viewMode: .sourceAccurate)
        }

        private func flag(_ node: some SyntaxProtocol, _ what: String) {
            let location = node.startLocation(converter: converter)
            problems.append("\(location.file):\(location.line): \(what)")
        }

        override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
            let module = node.path.map(\.name.text).joined(separator: ".")
            if !SpecLint.allowedImports.contains(module) {
                flag(node, "imports \(module); specs import only CandraDSL")
            }
            return .visitChildren
        }

        override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
            let name = node.macroName.text
            if name == "expect" || name == "require" {
                flag(node, "#\(name); checks belong in the DSL")
            }
            return .visitChildren
        }

        override func visit(_ node: BinaryOperatorExprSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "operator \(node.operator.text)")
            return .visitChildren
        }

        override func visit(_ node: PrefixOperatorExprSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "operator \(node.operator.text)")
            return .visitChildren
        }

        override func visit(_ node: UnresolvedTernaryExprSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "ternary")
            return .visitChildren
        }

        override func visit(_ node: IfExprSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "if")
            return .visitChildren
        }

        override func visit(_ node: GuardStmtSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "guard")
            return .visitChildren
        }

        override func visit(_ node: SwitchExprSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "switch")
            return .visitChildren
        }

        override func visit(_ node: ForStmtSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "for loop")
            return .visitChildren
        }

        override func visit(_ node: WhileStmtSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "while loop")
            return .visitChildren
        }

        override func visit(_ node: RepeatStmtSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "repeat loop")
            return .visitChildren
        }

        override func visit(_ node: SubscriptCallExprSyntax) -> SyntaxVisitorContinueKind {
            flag(node, "subscript")
            return .visitChildren
        }
    }
}
