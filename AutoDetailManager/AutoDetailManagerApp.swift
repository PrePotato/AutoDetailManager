import SwiftUI
import SwiftData

@main
struct AutoDetailManagerApp: App {
    let container: ModelContainer

    init() {
        let schema = Schema([
            Customer.self, Vehicle.self, DetailingPlan.self,
            Appointment.self, SelectedService.self, CarPhoto.self,
            HandoverForm.self, BusinessSettings.self
        ])
        // Local-only store (no iCloud). For automatic iPhone<->iPad sync,
        // a paid Apple Developer account is required; then change
        // cloudKitDatabase to .automatic and re-add the iCloud capability.
        let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        do {
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
        SeedData.run(context: container.mainContext)
        NotificationManager.requestAuthorization()
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(container)
    }
}

struct RootTabView: View {
    var body: some View {
        TabView {
            CalendarView()
                .tabItem { Label(LocalizedStringKey("tab.calendar"), systemImage: "calendar") }
            CustomersView()
                .tabItem { Label(LocalizedStringKey("tab.customers"), systemImage: "person.2") }
            PlansView()
                .tabItem { Label(LocalizedStringKey("tab.plans"), systemImage: "list.bullet.rectangle") }
            SettingsView()
                .tabItem { Label(LocalizedStringKey("tab.settings"), systemImage: "gear") }
        }
    }
}

/// Seeds default detailing plans and a settings record on first launch.
enum SeedData {
    static func run(context: ModelContext) {
        let planCount = (try? context.fetch(FetchDescriptor<DetailingPlan>()))?.count ?? 0
        if planCount == 0 {
            let defaults: [(String, String, Double, Bool, Int)] = [
                ("Basis-Wäsche", "Außenwäsche, Felgen, Trocknen", 49, false, 0),
                ("Innenreinigung", "Saugen, Oberflächen, Scheiben innen", 79, false, 1),
                ("Komplett-Aufbereitung", "Innen + Außen, Politur", 199, false, 2),
                ("Keramikversiegelung", "Langzeitschutz Lack", 399, false, 3),
                ("Lederpflege", "Reinigung + Pflege", 39, true, 4),
                ("Geruchsentfernung (Ozon)", "Ozonbehandlung", 49, true, 5)
            ]
            for d in defaults {
                context.insert(DetailingPlan(name: d.0, planDescription: d.1, price: d.2, isAddOn: d.3, sortOrder: d.4))
            }
        }

        let settingsCount = (try? context.fetch(FetchDescriptor<BusinessSettings>()))?.count ?? 0
        if settingsCount == 0 {
            let s = BusinessSettings()
            s.businessName = "FreshRide Mobile Detailing"
            context.insert(s)
        }
        try? context.save()
    }
}
