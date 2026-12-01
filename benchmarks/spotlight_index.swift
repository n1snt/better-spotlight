import Foundation

let args = Array(CommandLine.arguments.dropFirst())
guard args.count >= 3, let warmups = Int(args[0]), let trials = Int(args[1]),
      warmups > 0, trials > 0 else {
    fputs("usage: spotlight_index WARMUPS TRIALS QUERY...\n", stderr)
    exit(2)
}
let queries = Array(args.dropFirst(2))
let roots = ["/Applications", "/System/Applications"].map {
    URL(fileURLWithPath: $0, isDirectory: true)
}
let query = NSMetadataQuery()
query.searchScopes = roots
query.notificationBatchingInterval = 0

func run(_ term: String, trial: Int?) throws {
    query.predicate = NSPredicate(
        format: "kMDItemContentType == %@ AND kMDItemFSName CONTAINS[cd] %@",
        "com.apple.application-bundle", term
    )
    var finished = false
    let observer = NotificationCenter.default.addObserver(
        forName: .NSMetadataQueryDidFinishGathering,
        object: query,
        queue: .main
    ) { _ in finished = true }
    let start = DispatchTime.now().uptimeNanoseconds
    guard query.start() else { throw NSError(domain: "SpotlightQuery", code: 1) }
    let deadline = Date(timeIntervalSinceNow: 60)
    while !finished && Date() < deadline {
        RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01))
    }
    let elapsed = DispatchTime.now().uptimeNanoseconds - start
    guard finished else {
        query.stop()
        NotificationCenter.default.removeObserver(observer)
        throw NSError(domain: "SpotlightQuery", code: 2,
                      userInfo: [NSLocalizedDescriptionKey: "timed out: \(term)"])
    }
    query.disableUpdates()
    let paths = (query.results as? [NSMetadataItem] ?? [])
        .compactMap { $0.value(forAttribute: "kMDItemPath") as? String }
        .sorted()
    query.enableUpdates()
    query.stop()
    NotificationCenter.default.removeObserver(observer)
    if let trial {
        let row: [String: Any] = [
            "query": term, "trial": trial, "elapsed_ns": elapsed, "paths": paths
        ]
        let data = try JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
        print(String(decoding: data, as: UTF8.self))
    }
}

do {
    for term in queries {
        for _ in 0..<warmups { try run(term, trial: nil) }
        for trial in 0..<trials { try run(term, trial: trial) }
    }
} catch {
    fputs("Spotlight metadata query failed: \(error)\n", stderr)
    exit(1)
}
