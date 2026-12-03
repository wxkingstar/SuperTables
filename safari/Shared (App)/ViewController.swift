//
//  ViewController.swift
//  Shared (App)
//
//  Created by 王鑫 on 2025/12/27.
//

import WebKit

#if os(iOS)
import UIKit
typealias PlatformViewController = UIViewController
#elseif os(macOS)
import Cocoa
import SafariServices
typealias PlatformViewController = NSViewController
#endif

let extensionBundleIdentifier = Bundle.main.bundleIdentifier! + ".Extension"

class ViewController: PlatformViewController, WKNavigationDelegate, WKScriptMessageHandler {

    @IBOutlet var webView: WKWebView!

    override func viewDidLoad() {
        super.viewDidLoad()

        self.webView.navigationDelegate = self

#if os(iOS)
        self.webView.scrollView.isScrollEnabled = false
#endif

        self.webView.configuration.userContentController.add(self, name: "controller")

        self.webView.loadFileURL(Bundle.main.url(forResource: "Main", withExtension: "html")!, allowingReadAccessTo: Bundle.main.resourceURL!)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
#if os(iOS)
        webView.evaluateJavaScript("show('ios')")
#elseif os(macOS)
        webView.evaluateJavaScript("show('mac')")

        SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: extensionBundleIdentifier) { (state, error) in
            guard let state = state, error == nil else {
                // Insert code to inform the user that something went wrong.
                return
            }

            DispatchQueue.main.async {
                if #available(macOS 13, *) {
                    webView.evaluateJavaScript("show('mac', \(state.isEnabled), true)")
                } else {
                    webView.evaluateJavaScript("show('mac', \(state.isEnabled), false)")
                }
            }
        }
#endif
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
#if os(macOS)
        if (message.body as! String != "open-preferences") {
            return
        }

        // First, ensure Safari is running by opening it
        let safariURL = URL(fileURLWithPath: "/Applications/Safari.app")

        if #available(macOS 10.15, *) {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true

            NSWorkspace.shared.openApplication(at: safariURL, configuration: configuration) { (_, openError) in
                if openError != nil {
                    DispatchQueue.main.async {
                        self.showSafariOpenError()
                    }
                    return
                }

                // Give Safari a moment to fully launch before opening preferences
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    self.openExtensionPreferences()
                }
            }
        } else {
            // Fallback for macOS 10.14
            NSWorkspace.shared.launchApplication("Safari")

            // Give Safari a moment to fully launch before opening preferences
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.openExtensionPreferences()
            }
        }
#endif
    }

#if os(macOS)
    private func showSafariOpenError() {
        let alert = NSAlert()
        alert.messageText = "Unable to open Safari"
        alert.informativeText = "Please open Safari manually and go to Safari > Settings > Extensions to enable SuperTables."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private func openExtensionPreferences(retryCount: Int = 0) {
        SFSafariApplication.showPreferencesForExtension(withIdentifier: extensionBundleIdentifier) { error in
            DispatchQueue.main.async {
                if let error = error {
                    // 重试最多 3 次，每次等待更长时间
                    if retryCount < 3 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            self.openExtensionPreferences(retryCount: retryCount + 1)
                        }
                        return
                    }

                    // 重试失败后，尝试用 AppleScript 打开
                    self.openSafariExtensionsViaAppleScript()
                } else {
                    NSApp.terminate(self)
                }
            }
        }
    }

    private func openSafariExtensionsViaAppleScript() {
        // 尝试用简单的 AppleScript 打开 Safari 设置（不需要辅助功能权限）
        let script = """
        tell application "Safari"
            activate
        end tell
        """

        var errorInfo: NSDictionary?
        if let appleScript = NSAppleScript(source: script) {
            appleScript.executeAndReturnError(&errorInfo)
        }

        // 显示引导提示
        let alert = NSAlert()
        alert.messageText = "请手动启用扩展"
        alert.informativeText = "Safari 已打开。请按以下步骤操作：\n\n1. 点击菜单栏 Safari > 设置（或按 ⌘,）\n2. 点击「扩展」标签\n3. 勾选启用 SuperTables"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "好的")
        alert.runModal()
    }
#endif

}
