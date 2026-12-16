import AVFoundation
import Capacitor
import Contacts
import MessageUI
import UIKit

/// 把 index.html 裡的功能接到 iOS：手電筒、通訊錄、撥號、簡訊、電量、按鍵震動。
/// JS 端用 Capacitor.registerPlugin('NokiaNative') 取得。
@objc(NokiaNativePlugin)
public class NokiaNativePlugin: CAPPlugin, CAPBridgedPlugin, MFMessageComposeViewControllerDelegate {
    public let identifier = "NokiaNativePlugin"
    public let jsName = "NokiaNative"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "setTorch", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getContacts", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "call", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "sendSMS", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getBattery", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "tap", returnType: CAPPluginReturnPromise)
    ]

    private lazy var haptic = UIImpactFeedbackGenerator(style: .light)
    private var pendingSMS: CAPPluginCall?

    // MARK: 手電筒

    @objc func setTorch(_ call: CAPPluginCall) {
        let on = call.getBool("on") ?? false
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else {
            call.reject("此裝置沒有閃光燈", "NO_TORCH")
            return
        }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if on {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            call.resolve()
        } catch {
            call.reject("無法控制閃光燈", "TORCH_FAILED", error)
        }
    }

    // MARK: 通訊錄

    @objc func getContacts(_ call: CAPPluginCall) {
        let store = CNContactStore()
        store.requestAccess(for: .contacts) { granted, _ in
            guard granted else {
                call.reject("沒有通訊錄權限", "DENIED")
                return
            }
            let keys: [CNKeyDescriptor] = [
                CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
                CNContactPhoneNumbersKey as CNKeyDescriptor
            ]
            let request = CNContactFetchRequest(keysToFetch: keys)
            request.sortOrder = .userDefault          // 跟 iPhone 通訊錄 app 的順序一樣
            var list: [[String: String]] = []
            do {
                try store.enumerateContacts(with: request) { contact, _ in
                    // 每個號碼各一筆，名字後面加上 iOS 的標籤（Mobile、Home…）方便分辨
                    let many = contact.phoneNumbers.count > 1
                    let full = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
                    for phone in contact.phoneNumbers {
                        let num = phone.value.stringValue
                        var name = full.isEmpty ? num : full
                        if many, let label = phone.label {
                            name += " (" + CNLabeledValue<CNPhoneNumber>.localizedString(forLabel: label) + ")"
                        }
                        list.append(["name": name, "num": num])
                    }
                }
                call.resolve(["contacts": list])
            } catch {
                call.reject("讀取通訊錄失敗", "READ_FAILED", error)
            }
        }
    }

    // MARK: 撥號

    @objc func call(_ call: CAPPluginCall) {
        let number = (call.getString("number") ?? "").filter { $0.isNumber || $0 == "+" }
        guard !number.isEmpty, let url = URL(string: "tel:" + number) else {
            call.reject("號碼無效", "BAD_NUMBER")
            return
        }
        // iOS 會先跳出確認視窗，按下撥打後交給內建的電話 app
        DispatchQueue.main.async {
            UIApplication.shared.open(url) { ok in
                ok ? call.resolve() : call.reject("無法撥號", "CANNOT_CALL")
            }
        }
    }

    // MARK: 簡訊

    @objc func sendSMS(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            guard MFMessageComposeViewController.canSendText() else {
                call.reject("此裝置不能傳簡訊", "CANNOT_SEND")
                return
            }
            guard self.pendingSMS == nil, let host = self.bridge?.viewController else {
                call.reject("簡訊視窗已經開著", "BUSY")
                return
            }
            let vc = MFMessageComposeViewController()
            vc.messageComposeDelegate = self
            vc.body = call.getString("body") ?? ""
            if let to = call.getString("to"), !to.isEmpty { vc.recipients = [to] }
            self.pendingSMS = call
            host.present(vc, animated: true)
        }
    }

    public func messageComposeViewController(_ controller: MFMessageComposeViewController,
                                             didFinishWith result: MessageComposeResult) {
        controller.dismiss(animated: true)
        let name: String
        switch result {
        case .sent: name = "sent"
        case .cancelled: name = "cancelled"
        default: name = "failed"
        }
        pendingSMS?.resolve(["result": name])
        pendingSMS = nil
    }

    // MARK: 電量

    @objc func getBattery(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let device = UIDevice.current
            device.isBatteryMonitoringEnabled = true
            let level = device.batteryLevel
            call.resolve([
                "level": level < 0 ? -1 : Int((level * 100).rounded()),
                "charging": device.batteryState == .charging || device.batteryState == .full
            ])
        }
    }

    // MARK: 按鍵震動

    @objc func tap(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            self.haptic.impactOccurred()
            self.haptic.prepare()
            call.resolve()
        }
    }
}
