import SwiftUI
import UIKit

enum AppTab: String, CaseIterable {
    case today, life, pauses, settings

    var title: String { rawValue.capitalized }
    var icon: String {
        switch self {
        case .today: "home"
        case .life: "grid"
        case .pauses: "pause"
        case .settings: "gear"
        }
    }
}

enum Route: Hashable {
    // Today
    case weeklyRecap, growMore, morningsWon
    // Life
    case weekDetail(Int), weeklyReview, chapters, howSpent, planWeek
    // Pauses
    /// The names are of the app or site concerned.
    case editLimit(String), addWebsite, blockedPage(String), pauseFlow(String)
    // Mornings
    case alarm, chooseChallenge
    // Settings
    case typicalDay
}

enum LifeSegment: String, CaseIterable {
    case now = "Now", whole = "Whole life", ahead = "Ahead"
}

@Observable
final class Router {
    var tab = AppTab.today
    var lifeSegment = LifeSegment.now
    var path: [Route] = []
    var loggingMoment = false

    func select(_ new: AppTab) {
        path = []
        tab = new
    }

    func push(_ route: Route) { path.append(route) }
    func back() { if !path.isEmpty { path.removeLast() } }
}

struct AppShell: View {
    let profile: UserProfile
    @State private var router = Router()
    /// Set by the Shortcuts action: the app to pause, waiting to be shown.
    @AppStorage(PauseRequest.key) private var pendingPause = ""

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.path) {
            root.navigationDestination(for: Route.self, destination: destination)
        }
        .fullScreenCover(isPresented: $router.loggingMoment) { LogMomentView().environment(router) }
        .environment(router)
        .onChange(of: pendingPause, initial: true) { _, name in
            guard !name.isEmpty else { return }
            // A request left over from while the gate or onboarding was showing is dropped.
            let age = Date().timeIntervalSince1970 - UserDefaults.standard.double(forKey: PauseRequest.stampKey)
            guard age < 120 else { pendingPause = ""; return }
            router.loggingMoment = false
            router.select(.pauses)
            router.push(.pauseFlow(name))
            pendingPause = ""
        }
        #if DEBUG
        .onAppear(perform: openLaunchRoute)
        #endif
    }

    @ViewBuilder
    private var root: some View {
        switch router.tab {
        case .today: TodayView()
        case .life: LifeView(profile: profile)
        case .pauses: PausesView()
        case .settings: SettingsTabView(profile: profile)
        }
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .weeklyRecap: WeeklyRecapView()
        case .growMore: GrowMoreView()
        case .morningsWon: MorningsWonView()
        case .weekDetail(let index): WeekView(profile: profile, index: index)
        case .weeklyReview: WeeklyReviewView(profile: profile)
        case .chapters: ChaptersView(profile: profile)
        case .howSpent: HowSpentView(profile: profile)
        case .planWeek: PlanWeekView(profile: profile)
        case .editLimit(let name): EditLimitView(name: name)
        case .addWebsite: AddWebsiteView()
        case .blockedPage(let domain): BlockedPageView(profile: profile, domain: domain)
        case .pauseFlow(let name): PauseFlowView(name: name)
        case .alarm: AlarmView()
        case .chooseChallenge: ChooseChallengeView()
        case .typicalDay: TypicalDayView(profile: profile)
        }
    }

    #if DEBUG
    /// Launch args `-tab life -segment ahead -screen weeklyRecap`, to open a screen directly. Debug builds only.
    private func openLaunchRoute() {
        let args = UserDefaults.standard
        if let tab = args.string(forKey: "tab").flatMap(AppTab.init) { router.tab = tab }
        switch args.string(forKey: "segment") {
        case "whole": router.lifeSegment = .whole
        case "ahead": router.lifeSegment = .ahead
        default: break
        }
        let routes: [String: Route] = [
            "weeklyRecap": .weeklyRecap, "growMore": .growMore, "morningsWon": .morningsWon,
            "weekDetail": .weekDetail(1565), "weeklyReview": .weeklyReview, "chapters": .chapters,
            "howSpent": .howSpent, "planWeek": .planWeek, "editLimit": .editLimit("Instagram"), "addWebsite": .addWebsite,
            "blockedPage": .blockedPage("instagram.com"), "pauseFlow": .pauseFlow("Instagram"), "alarm": .alarm,
            "chooseChallenge": .chooseChallenge, "typicalDay": .typicalDay,
        ]
        if let route = args.string(forKey: "screen").flatMap({ routes[$0] }) { router.path = [route] }
        if args.string(forKey: "screen") == "logMoment" { router.loggingMoment = true }
    }
    #endif
}

/// Figma's tab bar: four tabs and a round button to log a moment.
struct TabBar: View {
    @Environment(Router.self) private var router

    /// False on phones with a home button, where the bar has no inset to reach into.
    private var hasHomeIndicator: Bool {
        let window = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first
        return (window?.safeAreaInsets.bottom ?? 34) > 0
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                let selected = router.tab == tab
                Button { router.select(tab) } label: {
                    VStack(spacing: 3) {
                        Icon(tab.icon, 22, selected ? OL.ink : OL.muted)
                        Text(tab.title).type(.small, selected ? OL.ink : OL.sub)
                    }
                }
                .accessibilityAddTraits(selected ? .isSelected : [])
                Spacer(minLength: 0)
            }
            Button { router.loggingMoment = true } label: {
                IconCircle(icon: "plus", diameter: 52, iconSize: 26, fill: OL.ink, color: .white)
            }
            .accessibilityLabel("Log a moment")
        }
        .buttonStyle(PressStyle())
        .padding(.init(top: 10, leading: 28, bottom: 0, trailing: 20))
        .frame(height: 62, alignment: .top)
        // The bar ends 25pt above the screen's edge, inside the bottom safe area.
        .padding(.bottom, hasHomeIndicator ? -9 : 8)
    }
}

/// Screens draw their own headers, so the navigation bar is hidden. This keeps swipe-back working.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
