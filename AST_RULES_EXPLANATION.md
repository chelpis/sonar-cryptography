# Sonar Cryptography Plugin 解析與檢測機制 (JavaScript & Go)

這份文件旨在解釋 `sonar-cryptography` 專案中，針對 **JavaScript** 與 **Go** 兩種語言，是如何進行 **AST (Abstract Syntax Tree) 解析**，以及在哪裡定義與套用 **密碼學檢測規則 (Rules)**。

---

## 總覽架構

整個 Sonar 檢測機制的基礎是 `com.ibm.engine` 提供的 `DetectionExecutive` 框架。
無論是哪種語言，核心步驟通常為：
1. **Sensor 進入點：** 讀取原始碼檔案，並使用特定語言的 Parser 將其轉化為 AST。
2. **AST 遍歷與比對：** 透過 `DetectionExecutive` 結合定義好的 Rules 去比對 AST 節點特徵。
3. **發現 (Finding) 與轉換：** 符合特徵的 AST 節點會被轉換成 `INode`，最終由 `Aggregator` 收集起來。

---

## Go (Golang) 的機制

Go 語言的切入方式稍微不同，因為它必須配合 SonarQube 的 Go Plugin (`sonar-go`) 架構來實作 AST 訪問。

### 1. AST 解析在哪裡？

Go 的檔案掃描進入點是在 **`CryptoGoSensor.java`** (`go/src/main/java/com/ibm/plugin/CryptoGoSensor.java`)。

它底層使用了 `sonar-go` 提供的 `ASTConverter` 以及 `GoConverter`（依賴外部的 Go parser）來將 Go 原始碼解析出 `Tree` (Sonar-Go 的 AST 結構)。

```java
// CryptoGoSensor.java 中的 analyseDirectory 方法
Map<String, TreeOrError> treeOrErrorMap = converter.parse(filenameToContentMap, moduleName); 
// 這裡將 Go 檔案內容送到 converter 去解析成 AST Tree
```

### 2. Rule 定義與套用在哪裡？

**規則集註冊：**
Go 所有的規則是由 **`GoRuleList.java`** 註冊，主要會掛載 **`GoInventoryRule`**。
而具體的密碼學判斷邏輯，則是收集在 **`GoDetectionRules.java`** 中（回傳諸如 `GoCryptoAES`、`GoCryptoSHA256` 等）。

**單一 Rule 的長相：**
以 `GoCryptoAES.java` (`go/src/main/java/com/ibm/plugin/rules/detection/gocrypto/GoCryptoAES.java`) 為例，同樣是使用 `DetectionRuleBuilder` 建立。它會指定要找 `crypto/aes` package 底下的 `NewCipher` 函數呼叫：

```java
// GoCryptoAES.java
private static final IDetectionRule<Tree> NEW_CIPHER =
        new DetectionRuleBuilder<Tree>()
                .createDetectionRule()
                .forObjectTypes("crypto/aes")
                .forMethods("NewCipher")
                .shouldBeDetectedAs(new ValueActionFactory<>("AES"))
                .withMethodParameter("[]byte")
                // ... 定義參數提取邏輯
                .buildForContext(new CipherContext())
                .inBundle(() -> "GoCrypto");
```

**套用 Rule 到 AST (Fit Rules)：**
因為 Go AST 採用 Visitor Pattern，真正的掛載點在 **`GoBaseDetectionRule.java`**。

它告訴 `sonar-go` 當遇到 `BlockTree` (區塊代碼) 時，呼叫 `analyzeFunction`。而在 `analyzeFunction` 中才正式啟動 `DetectionExecutive`：

```java
// GoBaseDetectionRule.java
@Override
public void initialize(@Nonnull InitContext init) {
    // 註冊當 SonarGo AST 走到 BlockTree 時，要執行這個 Listener
    init.register(BlockTree.class, this::analyzeFunction);
}

private void analyzeFunction(@Nonnull CheckContext ctx, @Nonnull Tree tree) {
    GoScanContext scanContext = new GoScanContext(ctx);
    // 把所有寫好的 GoDetectionRules 套用進去
    detectionRules.forEach(rule -> {
        DetectionExecutive<GoCheck, Tree, Symbol, GoScanContext> detectionExecutive =
                GoAggregator.getLanguageSupport()
                        .createDetectionExecutive(tree, rule, scanContext);
        detectionExecutive.subscribe(this);
        detectionExecutive.start(); // 開始執行規則檢測
    });
}
```

---

## 結論與比較

| 特性 | Go |
|---|---|
| **進入點 (Sensor)** | `CryptoGoSensor.java` |
| **AST Parser** | `sonar-go` (`GoConverter`) |
| **AST 節點型別** | `Tree` (Sonar API) |
| **Rule 定義位置** | `GoDetectionRules` / `gocrypto/*` |
| **Rule 套用方式** | 在 `JsSensor` 直接遍歷 Root AST 執行 `DetectionExecutive` | 在 `GoBaseDetectionRule` 註冊 Visitor Listener，走到 AST Block 時才引發 `DetectionExecutive` |

兩者最終都會回歸到使用 `DetectionRuleBuilder` (Builder API) 來定義尋找哪些密碼套件結構，並透過相同的 `DetectionExecutive` 引擎來執行核心的特徵比對邏輯。
