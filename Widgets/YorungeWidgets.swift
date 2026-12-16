import ActivityKit
import SwiftUI
import WidgetKit

struct DayEntry: TimelineEntry {
  let date: Date
  let text: String
}
struct Provider: TimelineProvider {
  let index: Int
  func placeholder(in context: Context) -> DayEntry { DayEntry(date: .now, text: "Yörünge") }
  func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
    completion(entry())
  }
  func entry() -> DayEntry {
    if let group = Bundle.main.object(forInfoDictionaryKey: "WidgetGroup") as? String,
      let d = UserDefaults(suiteName: group), let stamp = d.object(forKey: "refresh") as? Date,
      Calendar.current.isDateInToday(stamp), let lines = d.stringArray(forKey: "summary"),
      lines.indices.contains(index)
    {
      return DayEntry(date: .now, text: lines[index])
    }
    return DayEntry(date: .now, text: "Yörünge’yi açın")
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
    completion(Timeline(entries: [entry()], policy: .after(Date().addingTimeInterval(900))))
  }
}
struct Summary: Widget {
  let index: Int
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "Yorunge\(index)", provider: Provider(index: index)) { entry in
      Text(entry.text).containerBackground(.background, for: .widget).widgetURL(
        URL(string: "yorunge://calendar"))
    }.configurationDisplayName(["Sırada", "Bugün", "Görevler", "Önemli tarih", "Çalışma"][index])
      .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
  }
}
struct LiveFocus: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: FocusAttributes.self) { context in
      HStack {
        Text(context.state.phase)
        Text(context.state.end, style: .timer)
        Link("Aç", destination: URL(string: "yorunge://focus")!)
      }.padding()
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) { Text(context.state.phase) }
        DynamicIslandExpandedRegion(.trailing) { Text(context.state.end, style: .timer) }
      } compactLeading: {
        Image(systemName: "timer")
      } compactTrailing: {
        Text(context.state.end, style: .timer)
      } minimal: {
        Image(systemName: "timer")
      }
      .widgetURL(URL(string: "yorunge://focus"))
    }
  }
}
@main struct YorungeWidgets: WidgetBundle {
  var body: some Widget {
    Summary(index: 0)
    Summary(index: 1)
    Summary(index: 2)
    Summary(index: 3)
    Summary(index: 4)
    LiveFocus()
  }
}
