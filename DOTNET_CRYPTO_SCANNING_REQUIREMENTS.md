# Sonar Cryptography: .NET Crypto Scanning 需求與實作計畫

## 相關 Repository
- **主要偵測 Plugin**：https://github.com/chelpis/sonar-cryptography
- **主要 Server**：https://github.com/chelpis/cbomkit

## 主要需求
- **核心目標**：新增可支援掃描 **.NET cryptography library** 的功能。
- **目標版本**：以目前的 LTS 版本 **.NET 8** 為主。

## 時程安排
- **起始時間**：3/13 開始。
- **會議頻率**：每週五下午 2:00 進行 Sync。
- **開發策略**：以 **POC (Proof of Concept)** 為主，先確立掃描流程與基礎偵測能力，後續再逐步完善功能的「精確度」與「廣泛度」。

## Go 實作參考設計

目前專案中 Go 語言的 AST 解析與規則掛載架構，整合主要分為「AST 解析」與「Rule 定義套用」：

### 1. AST 解析進入點 (Sensor)
- **Go 的作法**：由 [`CryptoGoSensor.java`](./go/src/main/java/com/ibm/plugin/CryptoGoSensor.java) 擔任掃描進入點，它藉由底層 `sonar-go` 的轉換器 (`ASTConverter`) 將 `.go` 原始碼解析出 `Tree` 結構的 AST。

### 2. 規則定義與套用 (Detection Engine)
- **規則定義**：
  如同 Go 語言透過 [`GoDetectionRules.java`](./go/src/main/java/com/ibm/plugin/rules/detection/GoDetectionRules.java) 註冊規則，並使用 `DetectionRuleBuilder` 來描述特定的 AST 方法呼叫特徵 (如 `crypto/aes` 底下的 `NewCipher`)；在 .NET 實作中，我們也需要建立屬於 .NET 的 Rules (如 `DotNetDetectionRules`)，去配對 `System.Security.Cryptography` 下常見的方法（例如 `Aes.Create()`、`RSA.Create()` 等）。
- **規則套用**：
  在 Go 語言中，是在 [`GoBaseDetectionRule.java`](./go/src/main/java/com/ibm/plugin/rules/detection/GoBaseDetectionRule.java) 註冊 AST Visitor 的 Listener（當遍歷到 `BlockTree` 代碼區塊時），將當前 AST 節點拋給 `DetectionExecutive` 去套用所有定義的規則進行比對。

## 測試規劃

每次完成相關的 Code 修改，應循以下流程進行測試驗證：

1. **編譯 Plugin**：在 `sonar-cryptography` 專案中 Build 出最新的 `.jar` 檔。
2. **部署測試環境**：將該 jar 檔放入 `cbomkit` 專案目錄下。透過 `feat/file-url` 分支的 `docker-compose` 啟動，使用現有的 `build_and_run_docker_compose.sh` 命令進行測試。
3. **資料庫配置**：啟動前需確保資料庫設定正確，可以選擇使用 `docker-compose` 內建帶起的 DB，或連線 Local DB 來支撐 cbomkit 的完整運行。
4. **檢測結果驗證**：檢視產出的 `clyncak` 檔與後端分析報表，確認是否順利帶出 .NET 相關的密碼學元件掃描結果。
5. **產生測資**：必須自己動手建立包含各類 .NET 8 Cryptography 運用情境的測試專案/檔案，作為驗證檢測準確度使用的 Test Cases。

---

## TODO
- [ ] 將雙方 repo (`sonar-cryptography` 與 `cbomkit`) 的 visibility 調整為 **Private**。
