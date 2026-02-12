import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ZStack {
            if store.shouldShowAuth {
                AuthView()
            } else {
                TabView {
                    TodayView()
                        .tabItem {
                            Label("Home", systemImage: "house.fill")
                        }

                    GroupsView()
                        .tabItem {
                            Label("Groups", systemImage: "person.3.sequence.fill")
                        }

                    CreateEntryView()
                        .tabItem {
                            Label("Create", systemImage: "plus.circle.fill")
                        }

                    MemoriesView()
                        .tabItem {
                            Label("Memories", systemImage: "calendar.badge.clock")
                        }

                    SettingsView()
                        .tabItem {
                            Label("Settings", systemImage: "gearshape.fill")
                        }
                }
            }
        }
        .appScreenBackground()
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(AppStore(inMemory: true))
    }
}
