import Foundation
import FormEngine

// Scores recorded traces against the exercise specs.
//
//   swift run dominion-eval <file-or-folder>... [--specs <folder>] [--precision 0.8 --recall 0.8]
//                         [--require squat,push-up]
//
// With targets it exits 1 when any exercise misses them, when nothing was scored, or when a
// --require exercise has no recordings, so it can gate a spec change in CI.

let usage = """
Usage: dominion-eval <trace.json or folder>... [--specs <folder>] [--precision P] [--recall R] [--require id,id]
"""

var paths: [String] = []
var specsDir: String?
var precision: Double?
var recall: Double?
var required: [String] = []

/// Bad arguments exit 2: a gate that silently switches itself off is worse than no gate.
func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(("dominion-eval: " + message + "\n" + usage + "\n").utf8))
    exit(2)
}

func value(for flag: String, _ args: inout [String]) -> String {
    guard !args.isEmpty, !args[0].hasPrefix("--") else { fail("\(flag) needs a value") }
    return args.removeFirst()
}

func target(for flag: String, _ args: inout [String]) -> Double {
    let raw = value(for: flag, &args)
    guard let v = Double(raw), (0...1).contains(v) else { fail("\(flag) must be a number from 0 to 1, got \(raw)") }
    return v
}

var args = Array(CommandLine.arguments.dropFirst())
while !args.isEmpty {
    let arg = args.removeFirst()
    switch arg {
    case "--specs": specsDir = value(for: arg, &args)
    case "--precision": precision = target(for: arg, &args)
    case "--recall": recall = target(for: arg, &args)
    case "--require":
        required = value(for: arg, &args).split(separator: ",").map(String.init)
    case "-h", "--help":
        print(usage)
        exit(0)
    default:
        if arg.hasPrefix("--") { fail("unknown option \(arg)") }
        paths.append(arg)
    }
}
if paths.isEmpty { fail("no recordings given") }
if (precision == nil) != (recall == nil) { fail("give both --precision and --recall, or neither") }
if !required.isEmpty, precision == nil { fail("--require only applies with --precision and --recall") }

let library: ExerciseLibrary
do {
    library = try specsDir.map { try ExerciseLibrary(directory: URL(fileURLWithPath: $0)) } ?? ExerciseLibrary.bundled()
} catch {
    FileHandle.standardError.write(Data("Could not load exercise specs: \(error)\n".utf8))
    exit(2)
}

var files: [URL] = []
let fm = FileManager.default
for path in paths {
    var isDir: ObjCBool = false
    guard fm.fileExists(atPath: path, isDirectory: &isDir) else {
        FileHandle.standardError.write(Data("No such file: \(path)\n".utf8))
        exit(2)
    }
    let url = URL(fileURLWithPath: path)
    if isDir.boolValue {
        let found = fm.enumerator(at: url, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "json" } ?? []
        files += found.sorted { $0.path < $1.path }
    } else {
        files.append(url)
    }
}

var traces: [(name: String, trace: PoseTrace)] = []
var unreadable: [String] = []
let decoder = JSONDecoder()
for file in files {
    do {
        traces.append((file.lastPathComponent, try decoder.decode(PoseTrace.self, from: Data(contentsOf: file))))
    } catch {
        unreadable.append(file.lastPathComponent)
    }
}

let suite = EvalSuite.run(traces, library: library)
print(suite.text)
if !unreadable.isEmpty {
    print("\nNot a trace (ignored): " + unreadable.joined(separator: ", "))
}

if let precision, let recall {
    let failures = suite.failures(precision: precision, recall: recall, required: required)
    print("")
    if failures.isEmpty {
        print("PASS: every scored exercise meets precision \(precision) and recall \(recall), with exact rep counts.")
    } else {
        print("FAIL:\n" + failures.map { "  " + $0 }.joined(separator: "\n"))
        exit(1)
    }
}
