import SwiftUI
import WebKit

struct ContentView: View {
    @State private var selection = 0

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack {
                DashboardView(openSettings: { selection = 2 })
            }
            .tabItem { Label("Übersicht", systemImage: "circle.grid.2x2.fill") }
            .tag(0)

            NavigationStack { RobotMapView() }
                .tabItem { Label("Karte", systemImage: "map.fill") }
                .tag(1)

            NavigationStack { RobotTools() }
                .tabItem { Label("Mehr", systemImage: "square.grid.2x2") }
                .tag(3)

            NavigationStack { SettingsView() }
                .tabItem { Label("Einstellungen", systemImage: "slider.horizontal.3") }
                .tag(2)
        }
        .background(ZigmaPalette.canvas)
    }
}

private struct RobotTools: View {
    @EnvironmentObject var store: RobotStore
    var body: some View {
        List {
            if let url = store.webURL {
                Section("Auf dem Roboter") {
                    link("Räume & Zonen", "square.dashed", "control", url)
                    link("Gespeicherte Karten", "map", "maps", url)
                    link("Zeitpläne", "calendar", "schedules", url)
                    link("Erweiterte Einstellungen", "gearshape", "settings", url)
                }
                Section {
                    link("Gesamte Weboberfläche", "globe", "", url)
                } footer: {
                    Text("Welche Funktionen verfügbar sind, hängt von der Firmware ab. Fehlt ein Bereich, öffnet sich die Startseite.")
                }
            } else {
                NavigationLink { SettingsView() } label: {
                    Label("Roboter verbinden", systemImage: "network")
                }
            }
        }
        .id(store.connectionID)
        .navigationTitle("Mehr")
    }

    private func link(_ title: String, _ symbol: String, _ page: String, _ url: URL) -> some View {
        NavigationLink {
            RobotPage(root: url, page: page, identity: store.connectionID)
                .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
        } label: { Label(title, systemImage: symbol) }
    }
}

private struct RobotPage: View {
    let root: URL
    let page: String
    let identity: UUID
    @EnvironmentObject var store: RobotStore
    @Environment(\.dismiss) var dismiss
    @State private var loading = true
    @State private var failed = false
    @State private var revision = 0

    var body: some View {
        ZStack {
            if identity == store.connectionID && !failed {
                LocalDashboard(root: root, page: page, loading: $loading, failed: $failed)
                    .id(revision)
                if loading { ProgressView("Wird geladen …").padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16)) }
            } else {
                ContentUnavailableView("Verbindung unterbrochen", systemImage: "wifi.slash",
                    description: Text("Prüfe WLAN, Roboteradresse und den Zugriff auf das lokale Netzwerk."))
            }
        }
        .onChange(of: store.connectionID) { _, _ in dismiss() }
        .toolbar {
            Button { failed = false; loading = true; revision += 1 } label: {
                Label("Neu laden", systemImage: "arrow.clockwise")
            }
        }
    }
}

private struct LocalDashboard: UIViewRepresentable {
    let root: URL
    let page: String
    @Binding var loading: Bool
    @Binding var failed: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: .zero, configuration: config)
        view.uiDelegate = context.coordinator
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: root, timeoutInterval: 12))
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}
    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.navigationDelegate = nil
        view.stopLoading()
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        func webView(_ view: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            guard frame.isMainFrame, local(frame.request.url),
                  let controller = view.window?.rootViewController,
                  controller.presentedViewController == nil else { completionHandler(false); return }
            let alert = UIAlertController(title: "Zigma Free", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in completionHandler(false) })
            alert.addAction(UIAlertAction(title: "Bestätigen", style: .default) { _ in completionHandler(true) })
            controller.present(alert, animated: true)
        }

        let screen: LocalDashboard
        var attempted = false
        var selected = false
        init(_ screen: LocalDashboard) { self.screen = screen }

        func local(_ url: URL?) -> Bool {
            guard let url else { return false }
            return url.scheme == screen.root.scheme && url.host == screen.root.host &&
                url.port == screen.root.port && url.user == nil && url.password == nil
        }

        func webView(_ view: WKWebView, decidePolicyFor action: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            decisionHandler(local(action.request.url) && action.targetFrame?.isMainFrame == true ? .allow : .cancel)
        }

        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            guard local(view.url), let url = view.url, ["", "/"].contains(url.path),
                  url.query == nil else { screen.loading = false; return }
            if !attempted, let key = KeychainStore.read() {
                attempted = true
                view.callAsyncJavaScript("""
                    if (location.origin !== new URL(base).origin || location.pathname !== '/' ||
                        location.search || !document.querySelector('#access-form') ||
                        !document.querySelector('.nav-item[data-page="control"]')) return false;
                    sessionStorage.setItem('zigma-key', key);
                    return true;
                    """, arguments: ["base": screen.root.absoluteString, "key": key], in: nil, in: .defaultClient) { [weak view] result in
                    if case .success(let ok) = result, ok as? Bool == true { view?.reload() }
                    else { self.screen.loading = false }
                }
                return
            }
            screen.loading = false
            if !selected && !screen.page.isEmpty {
                selected = true
                view.callAsyncJavaScript("document.querySelector('.nav-item[data-page='+page+']')?.click()",
                    arguments: ["page": screen.page], in: nil, in: .defaultClient, completionHandler: nil)
            }
        }

        func webView(_ view: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if (error as NSError).code != NSURLErrorCancelled { screen.failed = true }
        }
        func webView(_ view: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            webView(view, didFail: navigation, withError: error)
        }
        func webViewWebContentProcessDidTerminate(_ view: WKWebView) { screen.failed = true }
    }
}
