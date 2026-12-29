import Flutter
import UIKit
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "digitalgardrop/ios",
                                       binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, reply in
      guard call.method == "sayfa" else { reply(FlutterMethodNotImplemented); return }
      guard let args = call.arguments as? [String:String],
            let raw = args["adres"], let url = URL(string: raw),
            let token = args["oturum"], !token.isEmpty,
            url.scheme == "https" || url.scheme == "http",
            url.host != nil, url.user == nil, url.password == nil,
            let root = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
              .first(where: { $0.activationState == .foregroundActive })?.windows
              .first(where: { $0.isKeyWindow })?.rootViewController,
            root.presentedViewController == nil else {
        reply(FlutterError(code: "ekran", message: "Ekran açılamadı", details: nil)); return
      }
      let page = GardropSayfa()
      page.adres = url
      page.viewer = args["viewer"]
      page.yanit = reply
      let nav = UINavigationController(rootViewController: page)
      nav.modalPresentationStyle = .fullScreen
      root.present(nav, animated: true) { page.basla(token) }
    }
  }
}

// Her ekran yalnızca geçerli hesaba ait geçici bir WebKit oturumu kullanır.
private final class GardropSayfa: UIViewController, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
  var adres: URL!
  var viewer: String?
  var yanit: FlutterResult?
  private var web: WKWebView!
  private let spinner = UIActivityIndicatorView(style: .medium)
  private var dosya: URL?

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    let style = """
      const css = document.createElement('style');
      css.textContent = '.dg-topbar,.dg-navigation,.dg-skip-link,.dg-footer{display:none!important}.dg-main{padding-top:12px!important}';
      document.head.appendChild(css);
      """
    config.userContentController.addUserScript(WKUserScript(source: style, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
    web = WKWebView(frame: .zero, configuration: config)
    web.navigationDelegate = self
    web.uiDelegate = self
    web.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(web)
    NSLayoutConstraint.activate([
      web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      web.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
    ])
    navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(kapat))
    navigationItem.rightBarButtonItems = [
      UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(yenile)),
      UIBarButtonItem(customView: spinner)
    ]
  }

  func basla(_ token: String) {
    loadViewIfNeeded()
    let secure = adres.scheme == "https" ? "; Secure" : ""
    let header = "DigitalGardrop.Identity=\(token); Path=/; HttpOnly; SameSite=Lax\(secure)"
    guard let cookie = HTTPCookie.cookies(withResponseHeaderFields: ["Set-Cookie": header], for: adres).first else {
      bitir("login"); return
    }
    web.configuration.websiteDataStore.httpCookieStore.setCookie(cookie) { [weak self] in self?.yenile() }
  }
  @objc private func yenile() { web.load(URLRequest(url: adres)) }
  @objc private func kapat() { bitir("ok") }
  private func bitir(_ durum: String) {
    guard let callback = yanit else { return }
    yanit = nil
    web.stopLoading()
    dismiss(animated: true) { callback(durum) }
  }
  private func yerel(_ url: URL) -> Bool {
    url.scheme == adres.scheme && url.host == adres.host && url.port == adres.port
  }
  func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
               decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    guard let url = action.request.url, yerel(url) else { decisionHandler(.cancel); return }
    if url.path.lowercased().hasPrefix("/account/") {
      decisionHandler(.cancel); bitir("login"); return
    }
    if action.shouldPerformDownload {
      decisionHandler(url.path.hasPrefix("/api/tryon/") && url.path.hasSuffix("/3d/model") ? .download : .cancel)
      return
    }
    decisionHandler(.allow)
  }
  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { spinner.startAnimating() }
  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    spinner.stopAnimating()
    title = webView.title?.components(separatedBy: " - ").first
    guard webView.url?.path.lowercased() == "/tryon/podium" else { return }
    guard let code = viewer else { return }
    webView.callAsyncJavaScript("""
      if (!customElements.get('model-viewer')) {
        const module = document.createElement('script');
        module.type = 'module'; module.textContent = viewer; document.head.appendChild(module);
      }
      """, arguments: ["viewer":code], in: nil, in: .page, completionHandler: nil)
  }


  private func hata(_ text: String) {
    spinner.stopAnimating()
    let alert = UIAlertController(title: "İşlem tamamlanamadı", message: text, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "Kapat", style: .cancel))
    alert.addAction(UIAlertAction(title: "Sayfayı yenile", style: .default) { [weak self] _ in self?.yenile() })
    present(alert, animated: true)
  }
  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    if (error as NSError).code != NSURLErrorCancelled { hata(error.localizedDescription) }
  }
  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    if (error as NSError).code != NSURLErrorCancelled { hata(error.localizedDescription) }
  }
  func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
               initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
    let alert = UIAlertController(title: "Onay", message: message, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "Vazgeç", style: .cancel) { _ in completionHandler(false) })
    alert.addAction(UIAlertAction(title: "Onaylıyorum", style: .default) { _ in completionHandler(true) })
    present(alert, animated: true)
  }
  func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
    download.delegate = self
  }
  func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
    guard let url = response.url, yerel(url), response.mimeType == "model/gltf-binary", dosya == nil else {
      completionHandler(nil); return
    }
    dosya = FileManager.default.temporaryDirectory.appendingPathComponent("kombin-\(UUID().uuidString).glb")
    completionHandler(dosya)
  }
  func downloadDidFinish(_ download: WKDownload) {
    guard let file = dosya else { return }
    let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
    sheet.popoverPresentationController?.barButtonItem = navigationItem.leftBarButtonItem
    sheet.completionWithItemsHandler = { [weak self] _,_,_,_ in
      try? FileManager.default.removeItem(at: file)
      self?.dosya = nil
    }
    present(sheet, animated: true)
  }
  func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
    if let file = dosya { try? FileManager.default.removeItem(at: file); dosya = nil }
    hata("Model indirilemedi.")
  }
  deinit { if let file = dosya { try? FileManager.default.removeItem(at: file) } }
}
