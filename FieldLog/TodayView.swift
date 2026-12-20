import SwiftUI
import SwiftData

struct TodayView: View {
    @Bindable var store: VisitStore
    @State private var logging = false
    @State private var date = Date.now
    @Environment(\.scenePhase) private var phase
    @Query(filter: #Predicate<Visit> { $0.syncedAt == nil }) private var pending: [Visit]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("FieldLog", systemImage: "mappin.and.ellipse")
                            .font(.headline.bold())
                        Spacer()
                        connection
                    }
                    Text("Today’s visits")
                        .font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text(date, format: .dateTime.weekday(.wide).month(.wide).day())
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.fog)
                }
                .padding(.horizontal, 22)
                .padding(.top, 8)
                HighStreet().frame(height: 132).padding(.top, -6)
            }
            .background(LinearGradient(colors: [Color(red: 0.83, green: 0.94, blue: 0.90), .paper],
                                       startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            if !store.online || !pending.isEmpty {
                Label(statusMessage, systemImage: store.online ? "arrow.triangle.2.circlepath" : "wifi.slash")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(store.online ? Color.pine : .amber)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20).padding(.top, 12)
            }
            DayList(date: date, store: store)
        }
        .background(Color.paper)
        .foregroundStyle(Color.ink)
        .safeAreaInset(edge: .bottom) {
            ActionBar(title: "Log visit", icon: "plus") { logging = true }
        }
        .sheet(isPresented: $logging) { VisitForm(store: store) }
        .sensoryFeedback(.success, trigger: pending.count) { old, new in new > old }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in date = .now }
        .onChange(of: phase) { _, value in if value == .active { date = .now } }
        .alert("Couldn’t update sync status", isPresented: $store.storageError) {
            Button("Retry") { store.sync() }
            Button("Later", role: .cancel) {}
        } message: { Text("Your visits are still on this phone. Check free space and retry.") }
    }

    private var statusMessage: String {
        if !store.online { return "Saved on this phone. Sync resumes when online." }
        if store.sending == nil { return "Saved on this phone. Retrying automatically." }
        return "Syncing \(pending.count) \(pending.count == 1 ? "visit" : "visits")…"
    }

    private var connection: some View {
        Menu {
            Section("Local sync demo") {
                Toggle("Simulate offline", isOn: $store.simulateOffline)
                Toggle("Fail next upload", isOn: $store.failNext)
            }
        } label: {
            Label(store.simulateOffline ? "Offline demo" : (store.online ? "Online" : "Offline"),
                  systemImage: store.online ? "wifi" : "wifi.slash")
                .font(.subheadline.bold())
                .foregroundStyle(store.online ? Color.pine : .amber)
                .padding(.horizontal, 13).padding(.vertical, 8)
                .background(.white.opacity(0.8), in: Capsule())
                .frame(minHeight: 44)
        }
        .accessibilityIdentifier("connection")
        .accessibilityHint("Opens sync simulation controls")
    }
}

private struct DayList: View {
    let store: VisitStore
    @Query private var visits: [Visit]

    init(date: Date, store: VisitStore) {
        self.store = store
        let day = Calendar.current.dateInterval(of: .day, for: date)!
        let start = day.start, end = day.end
        _visits = Query(filter: #Predicate<Visit> { $0.created >= start && $0.created < end },
                        sort: \.created, order: .reverse)
    }

    var body: some View {
        if visits.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "list.bullet.clipboard")
                    .font(.largeTitle).foregroundStyle(Color.pine)
                    .frame(width: 74, height: 74)
                    .background(Color.pine.opacity(0.08), in: Circle())
                Text("No visits yet").font(.title2.bold())
                Text("Tap Log visit at your first shop.\nYou can save even without signal.")
                    .foregroundStyle(Color.fog).multilineTextAlignment(.center)
            }.padding(.vertical, 62)
        } else {
            LazyVStack(spacing: 12) {
                HStack {
                    Text("\(visits.count) \(visits.count == 1 ? "visit" : "visits")").font(.headline)
                    Spacer()
                    Text("Newest first").font(.subheadline).foregroundStyle(Color.fog)
                }.padding(.bottom, 2)
                ForEach(visits) { visit in
                    VisitCard(visit: visit, sending: store.sending == visit.id)
                }
            }.padding(20)
        }
    }
}

private struct VisitCard: View {
    let visit: Visit
    let sending: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                if let data = visit.photo, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: 54, height: 54).clipShape(RoundedRectangle(cornerRadius: 13))
                        .accessibilityLabel("Shop front")
                } else {
                    Image(systemName: visit.outcome.icon).font(.title3)
                        .foregroundStyle(visit.outcome.tint)
                        .frame(width: 48, height: 48)
                        .background(visit.outcome.tint.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(visit.shop).font(.headline)
                    Text(visit.outcome.rawValue).font(.subheadline.weight(.medium)).foregroundStyle(visit.outcome.tint)
                }
            }
            if !visit.note.isEmpty {
                Text(visit.note).font(.subheadline).foregroundStyle(Color.fog)
            }
            Divider()
            HStack {
                Text(visit.created, style: .time).foregroundStyle(Color.fog)
                Spacer()
                if visit.syncedAt != nil {
                    Label("Synced", systemImage: "checkmark.circle.fill").foregroundStyle(Color.pine)
                } else if sending {
                    Label("Syncing", systemImage: "arrow.triangle.2.circlepath").foregroundStyle(Color.pine)
                } else {
                    Label(visit.failures == 0 ? "Pending" : "Retry queued", systemImage: "clock").foregroundStyle(Color.amber)
                }
            }.font(.footnote.weight(.semibold))
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.black.opacity(0.06)))
    }
}
