import SwiftUI
import WidgetKit

struct Entry: TimelineEntry { let date = Date() }
struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry() }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry()], policy: .never))
    }
}
@main struct SigningWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SigningWidget", provider: Provider()) { _ in EmptyView() }
    }
}
