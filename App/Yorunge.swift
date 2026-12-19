import SwiftUI

@main struct YorungeApp: App {
  @StateObject private var book = BookModel()
  @AppStorage("menu") var menu = true
  var body: some Scene {
    WindowGroup("Yörünge", id: "main") { Root().environmentObject(book) }
      #if os(macOS)
        .defaultSize(width: 1210, height: 845)
        .commands {
          SidebarCommands()
          CommandGroup(replacing: .newItem) {
            Button("Yeni görev") { book.new(.task) }.keyboardShortcut("n")
            Button("Yeni etkinlik") { book.new(.event, Date()) }.keyboardShortcut("e")
            Button("Bugün") {
              book.date = Date()
              book.page = .home
            }.keyboardShortcut("t")
            Button("Takvim") { book.page = .calendar }.keyboardShortcut("2")
            Button("Odak") { book.page = .focus }.keyboardShortcut(
              "f", modifiers: [.command, .shift])
          }
        }
      #endif
    #if os(macOS)
      MenuBarExtra(isInserted: $menu) {
        QuickMenu().environmentObject(book)
      } label: {
        Image(nsImage: OrbitMark.menuIcon).accessibilityLabel("Yörünge")
      }
    #endif
  }
}
struct Root: View {
  @EnvironmentObject var book: BookModel
  @Environment(\.scenePhase) var phase
  @AppStorage("appearance") var appearance = "Koyu"
  @AppStorage("autoLock") var autoLock = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("openingEnabled") private var openingEnabled = true
  @State private var launching = !ProcessInfo.processInfo.arguments.contains("-UITest")
  @State var left: Date?
  private var showingOpening: Bool { launching && openingEnabled && !reduceMotion }
  var body: some View {
    Group {
      if book.loading {
        ProgressView("Yörünge")
      } else if book.store == nil {
        Button("Depoyu yeniden aç") { Task { await book.start() } }
      } else if !book.unlocked {
        Button("Yörünge kilidini aç") { book.authenticate { book.unlocked = true } }
      } else {
        navigation.sheet(item: $book.edit) { item in
          Editor(item: item).modifier(Issue()).overlay {
            #if os(iOS)
              if phase != .active { Color(uiColor: .systemBackground).ignoresSafeArea() }
            #endif
          }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .disabled(showingOpening)
    .accessibilityHidden(showingOpening)
    .overlay {
      if showingOpening {
        Opening { withAnimation(.easeOut(duration: 0.3)) { launching = false } }
          .transition(.opacity)
      }
    }
    .onAppear { if !showingOpening { launching = false } }
    .onChange(of: reduceMotion) { _, reduced in if reduced { launching = false } }
    .overlay {
      #if os(iOS)
        if phase != .active { Color(uiColor: .systemBackground).ignoresSafeArea() }
      #endif
    }
    .tint(AppColors.accent).modifier(Issue()).preferredColorScheme(AppTheme.scheme(appearance))
    .environment(\.locale, Locale(identifier: "tr_TR")).environment(\.calendar, Calendar.book)
    .environment(\.timeZone, Calendar.book.timeZone)
    .task { await book.start() }
    .onOpenURL { url in
      launching = false
      book.page = url.host == "focus" ? .focus : url.host == "calendar" ? .calendar : .home
    }
    .onChange(of: phase) { _, state in
      #if os(macOS)
        if state == .inactive { left = Date() }
      #else
        if state == .background { left = Date() }
      #endif
      if state == .active, let left {
        if Date().timeIntervalSince(left) >= Double(autoLock) * 60 {
          book.financeOpen = false
          if UserDefaults.standard.bool(forKey: "appLock") { book.unlocked = false }
          if !book.unlocked || book.protected && book.edit?.kind.finance == true { book.edit = nil }
        }
        self.left = nil
        book.updateServices()
      }
    }
  }
  @ViewBuilder var navigation: some View {
    #if os(macOS)
      Group {
        if book.page == .home {
          NavigationStack { Dashboard().journalPage().toolbar(.visible, for: .windowToolbar) }
        } else {
          NavigationSplitView {
            JournalSidebar().navigationSplitViewColumnWidth(min: 192, ideal: 213, max: 258)
          } detail: {
            NavigationStack { screen(book.page).id(book.page) }
          }
        }
      }.frame(minWidth: 740, minHeight: 500)
    #else
      TabView(
        selection: Binding(
          get: { tab(book.page) },
          set: { book.page = [Page.home, .calendar, .focus, .notes, .settings][$0] })
      ) {
        NavigationStack { screen(.home) }.tabItem { Label("Bugün", systemImage: "house") }.tag(0)
        NavigationStack { screen(.calendar) }.tabItem { Label("Takvim", systemImage: "calendar") }
          .tag(1)
        NavigationStack { screen(.focus) }.tabItem { Label("Odak", systemImage: "timer") }.tag(2)
        NavigationStack { screen(.notes) }.tabItem { Label("Notlar", systemImage: "note.text") }
          .tag(3)
        NavigationStack {
          selector([.inbox] + Page.optional.filter(book.isVisible) + [.stats, .trash, .settings])
        }.tabItem { Label("Diğer", systemImage: "ellipsis") }.tag(4)
      }
    #endif
  }
  func tab(_ p: Page) -> Int {
    p == .home ? 0 : p == .calendar ? 1 : p == .focus ? 2 : p == .notes ? 3 : 4
  }
  func selector(_ pages: [Page]) -> some View {
    List(pages) { p in
      NavigationLink {
        screen(p)
      } label: {
        Label(p.rawValue, systemImage: p.icon)
      }
    }
    .navigationDestination(
      isPresented: Binding(
        get: { pages.contains(book.page) && book.page != .settings },
        set: {
          if !$0 && pages.contains(book.page) {
            book.page = .settings
          }
        })
    ) { screen(book.page) }
  }
  @ViewBuilder func screen(_ page: Page) -> some View {
    Group {
      switch page {
      case .home: Dashboard()
      case .calendar: Agenda()
      case .inbox:
        Records(kinds: [.task], rows: book.items.filter { $0.kind == .task && $0.date == nil })
      case .education, .language, .graduate, .academic, .fitness, .notes: Library(page: page)
      case .finance: Finance()
      case .stats: Statistics()
      case .focus: Focus()
      case .settings: Preferences()
      case .trash: Trash()
      }
    }.journalPage().navigationTitle(page == .home ? "Yörünge" : page.rawValue).toolbar {
      ToolbarItemGroup {
        #if os(macOS)
          if page != .home {
            Button {
              book.page = .home
            } label: {
              Label("Ana Sayfa", systemImage: "house")
            }
          }
        #endif
        Button {
          book.new(.task)
        } label: {
          Label("Görev ekle", systemImage: "plus")
        }.accessibilityIdentifier("newTask")
      }
    }
  }
}
#if os(macOS)
  struct QuickMenu: View {
    @EnvironmentObject var book: BookModel
    @Environment(\.openWindow) var open
    func show(_ page: Page) {
      book.page = page
      open(id: "main")
      NSApp.activate(ignoringOtherApps: true)
    }
    var body: some View {
      if book.unlocked {
        TimelineView(.periodic(from: .now, by: 60)) { t in
          ForEach(Array(book.day(t.date).filter { ($0.finish ?? .distantPast) > t.date }.prefix(2)))
          { x in
            Text(
              "\(x.date?.clock ?? "")  \(x.title) · \(max(0,Int((x.finish ?? t.date).timeIntervalSince(t.date)/60))) dk"
            )
          }
          if let s = book.session { Text("Odak · \(FocusClock.seconds(s,t.date)/60) dk") }
        }
        Button("Yeni görev") {
          show(.home)
          book.new(.task)
        }
        if book.isVisible(.finance) {
          Button("Yeni gider") {
            show(.finance)
            book.new(.movement)
          }
        }
        Button("Takvim") { show(.calendar) }
      }
      Button("Yörünge’yi aç") { show(.home) }
    }
  }
#endif
