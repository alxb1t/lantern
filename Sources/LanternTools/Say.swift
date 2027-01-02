import Foundation

/// A line of a program, to its standard output, or to another it is given: what `engine`, `cost` and `peak` say.
package func say(_ line: String, to output: FileHandle = .standardOutput) {
    output.write(Data((line + "\n").utf8))
}
