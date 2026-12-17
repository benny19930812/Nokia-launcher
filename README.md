# Nokia Launcher

Nokia 1280 的網頁版模擬器。單一 HTML 檔、零依賴、可離線執行。

**線上版：https://benny19930812.github.io/Nokia-launcher/**

![screen](docs/screen.png)

## 這是什麼

把 2010 年那支經典功能機 Nokia 1280 的介面完整重現在網頁上：128×112 的單色 LCD、多次點按輸入法、Snake、開機鈴聲，連長按紅鍵關機都在。

## 怎麼做的

**不是用 CSS 假裝點陣**，而是真的模擬一塊單色 LCD：

1. 所有畫面先繪製到一張離屏 `<canvas>`，解析度就是真機的 **128×112**
2. 逐像素計算亮度並二值化——低於門檻的變成墨色、其餘變成背光底色，得到真正的 1-bit 畫面
3. 放大整數倍輸出，搭配 `image-rendering: pixelated`，再疊一層 CSS 像素格線

字型是**內建的 5×7 點陣字型**，涵蓋完整 ASCII 32–126（98 個字），每個字直接寫成 7 列 × 5 欄的 0/1：

```js
'A:01110:10001:10001:11111:10001:10001:10001',
'S:01111:10000:10000:01110:00001:00001:11110',
```

繪製時照著 bitmap 填 `fillRect`，完全不經過瀏覽器的字型引擎。這一點是關鍵：先前試過用系統 monospace 在 8px 繪製再二值化，字型微調（hinting）會把筆畫壓成半透明灰階，砍成 1-bit 之後就變成殘缺的碎塊，完全無法閱讀。自己定義每個點才能保證筆畫落在像素格上。

選單反白、以及首頁那條黑底白字的斜切時間帶，都是用 `globalCompositeOperation = 'difference'` 做 XOR 畫出來的——先填黑色多邊形，再用 XOR 疊上時間，黑底自然反成白字。音效是 Web Audio 的單音方波。

## 功能

| 功能 | 說明 |
|---|---|
| 開機 | NOKIA 握手動畫 + 開機鈴聲 |
| 待機 | 訊號格／電量／電信商／時鐘，按數字直接進撥號 |
| Messages | 收件匣、閱讀、**多次點按輸入法**（2→a,b,c,2，850ms 逾時，`#` 切換 Abc/abc/ABC/123） |
| Contacts / Call log | 清單、詳細資料（Options：Call／Send message）、通話計時；待機按綠鍵開通話紀錄 |
| Games | Snake：4 種地圖（Classic、No walls、Cross、Tunnel）、5 段速度，各地圖最高分分開記錄 |
| Clock | 時鐘、鬧鐘（含 5 分鐘再響）、碼錶（計圈）、倒數計時 |
| Composer | 鈴聲編曲器：`1-7` 音符、`0` 休止、`8`/`9` 縮短／加長、`*` 八度、`#` 升記號；鬧鐘會播自己編的鈴聲 |
| Calculator / Torch | `*` 循環運算子、`#` 小數點 |
| Settings | 5 種背光主題、電信商名稱（含 CHIIKAWA／USAGI／HACHI）、音效開關、機身縮放、介面語言（English／中文），設定存 localStorage |

## 操作

滑鼠點擊機身上的按鍵，或用實體鍵盤：

| 按鍵 | 功能 |
|---|---|
| `↑` `↓` `←` `→` | 導覽 |
| `Enter` | OK / 選擇 |
| `Backspace` | 清除 / 返回 |
| `Z` `X` | 左 / 右軟鍵 |
| `C` `E` | 通話 / 結束鍵 |
| `0-9` `*` `#` | 數字鍵（多次點按輸入文字） |

長按紅色結束鍵約 1 秒關機，關機後按任意鍵開機。

其他長按：首頁長按 `*` 鎖住鍵盤（狀態列出現鎖頭，再長按 `*` 解鎖；鬧鐘響時仍可操作）；任何畫面長按 `0` 開關手電筒；撥號、寫簡訊、編曲時長按清除鍵（右軟鍵或 Backspace）一次清空；長按方向鍵會連續移動。

## 在手機上使用

版面是流體的，機身會依螢幕寬度縮放。點陣圖解析度由「實際顯示尺寸 × 裝置像素比」反推，讓每個 LCD 像素剛好落在整數個裝置像素上，在 Retina 螢幕上才不會出現寬窄不一的鋸齒。

手機上機身會**滿版填滿視窗**（上下不留白、不捲動），螢幕與鍵盤依比例分配剩餘高度，鍵盤六排剛好填滿下半部。

iPhone 用 Safari 開啟後，點分享鈕 →「加入主畫面」，就會以獨立視窗全螢幕執行（`display: standalone`），沒有網址列，圖示是同一套點陣字畫出來的 Nokia 螢幕。

## iOS App

用 [Capacitor](https://capacitorjs.com) 包成 iOS App（`ios/`），在 App 裡會接上真的手機功能，網頁版行為不變：

| 功能 | App 裡 |
|---|---|
| Contacts | 讀取 iPhone 通訊錄，中文名字用 10px 點陣字型顯示 |
| 撥號、簡訊 | 交給 iOS 撥號；簡訊打完會開系統簡訊視窗，內容已填好 |
| Call log | 記錄從 App 撥出的電話（iOS 不開放讀系統通話紀錄） |
| Torch | 打開閃光燈 |
| 狀態列 | 真實電量、充電動畫、Wi-Fi 狀態 |
| 鬧鐘、倒數計時 | App 在背景時用 iOS 本機通知提醒 |
| 震動 | 按鍵、Snake、開關機、響鈴各有不同震動 |

原生功能在 `ios/App/App/NokiaNativePlugin.swift`，網頁透過 `Capacitor.nativePromise('NokiaNative', …)` 呼叫。

```bash
npm install
npm run sync   # 複製網頁檔到 www/ 並同步到 iOS 專案
npm run open   # 用 Xcode 開啟，選自己的 Team 與 iPhone 後按 ⌘R
```

第一次（或升級 Capacitor、改 `capacitor.config.json` 之後）才需要 `npm run sync`。平常改完 `index.html` 或 `fonts/` 直接在 Xcode 按 ⌘R 即可：App target 的建置階段「Sync Web Files」會在每次建置前把網頁檔複製到 `ios/App/App/public`。

## 授權

MIT。開機鈴聲取自 Francisco Tárrega 的《Gran Vals》（1902，公有領域）。

中文點陣字型為 [Fusion Pixel 10px 台灣字形](https://github.com/TakWolf/fusion-pixel-font)，依 SIL Open Font License 1.1 授權，授權全文見 `fonts/OFL.txt`；它取用的上游字型授權放在 `fonts/licenses/`。
