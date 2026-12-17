# 餘燼地窖

原創暗黑奇幻 ARPG。《餘燼地窖》是 M01 原型的暫定名稱。v0.8.0 可探索隨機大型地下城，或進入經典三波地窖，打倒敵人並收集裝備、餘燼與治療掉落。

| 平台 | 操作 |
| --- | --- |
| PC | 點選「探索地下城」或「經典模式」後，WASD 或方向鍵移動、滑鼠瞄準、左鍵普攻、Q、E、R 對應可配置技能 |
| 橫向手機 | 點選「探索地下城」或「經典模式」後，在左下方按住並拖曳即可移動，右側四個技能。點按自動瞄準，按住並拖曳後放開可手動瞄準 |
| 效能測試 | 右上角「效能測試」選 25／50／100 隻。右上角切換畫質，面板內「返回冒險」回到三波關卡 |

## 開發與驗證

使用 Godot **4.7.2 stable** 及其單執行緒 Web Release 模板。

```sh
godot --headless --editor --import --quit
godot --headless --script tests/m01.gd
python3 tools/install_web_template.py
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
python3 -m http.server 8765 --directory build/web
```

從 `http://127.0.0.1:8765/` 開啟 Web 版。已安裝 Playwright 和 Chromium 時，可從專案根目錄執行 `node tests/web_movement.cjs` 驗證 Web 操作。Pages 工作流程在 `.github/workflows/web.yml`。版本與驗收看 [HANDOFF.md](HANDOFF.md)，美術來源看 [ASSET_CREDITS.md](ASSET_CREDITS.md)。

## M02 戰鬥測試場

打開右上角「效能測試」，再選「戰鬥測試場」。可對木樁施放技能、查看五秒 DPS、切換角色或木樁屬性，並測試六種異常及普通／菁英／首領的控場差異。用面板按鈕恢復資源、重置冷卻或測試受擊。退出會重開一般冒險。

Godot 回歸另執行 `godot --headless --script tests/m02.gd`。Web 匯出啟動後，使用 Playwright 執行 `node tests/web_combat.cjs`。若 Web 伺服器用 8765，設定 `POPO_WEB_URL=http://127.0.0.1:8765/`。

## M03 寶石構築台

點右上角「寶石構築台」（PC 按 G）。選擇預設與 Q/E/R 技能欄，選主動寶石、點一個輔助插槽與輔助寶石。可斷開或移除。配置開啟時戰鬥暫停，返回戰鬥即可用原操作施放。戰鬥測試場的「靶群」切換帶有可擊殺靶的配置，診斷命中、衍生觸發、法力和 DPS。瀏覽器本地保存三組配置（清除站點資料會清除）。

新增測試：`godot --headless --script tests/m03.gd`；Web 匯出後執行 `node tests/web_gems.cjs`（`POPO_PERF=1` 加跑壓力試驗）。


## M04 灰鐵裝備櫃

點畫面上方「裝備」或按 I。選擇武器、副手、護甲、足具或戒指，點一件裝備比較實際屬性，再穿戴或卸下。第一次遊玩提供四件普通裝備；正常冒險時，每波第 3 與第 8 隻怪會額外掉落裝備，走近即可拾取。第三波第 8 隻保底稀有。收藏與穿戴在本機瀏覽器保存。

新增測試可執行 `godot --headless --script tests/m04.gd`。匯出 Web 後執行 `node tests/web_gear.cjs` 驗證觸控穿戴、換裝、傷害與重整存檔。


## M05 灰鐵背包

點上方「背包」或按 I。背包可收 48 件裝備，五個裝備部位沿用。點道具比較、穿戴、收藏、鎖定或回收換餘燼。寶石收藏、構築台與待領戰利品都能從背包上方切換。寶石首次拾取會解鎖，重複自動回收，寶石收藏不佔裝備格。

正常冒險走近即可拾取。背包滿時裝備會保留在地上。打完、倒下或重整頁面後，可用「整理戰利品」取回待領道具。背包內「地面標示」可切換顯示全部、魔法以上或稀有以上。所有權、鎖定、餘燼與待領保存在本機。

新增驗證可執行 `godot --headless --script tests/m05.gd` 與 `node tests/web_loot.cjs`，以及立即重整與待領驗證 `node tests/web_loot_floor.cjs`。若同一 HTTP origin 另有 M04 網頁匯出，設定 `POPO_LEGACY_URL` 可在瀏覽器以實際 M04 存檔驗證升級。


## M06 怪物與菁英

右上角「效能測試」選擇初探／深窟／絕境，再按「返回冒險」開始該難度。開啟混合菁英後選 25／50／100 進入新敵群的壓力測試；關閉時保留 M05 三怪基準。戰鬥測試場右側可切換八種怪物、詞綴與難度，按生成怪物開始實戰；測試場及召援不掉正式戰利品。絕境才開放第二個相容詞綴。

Godot `tests/m06.gd` 驗證行為、詞綴、掉寶、限制及入口；`tests/m06_perf.gd` 為無渲染的固定步數 CPU 計時（非 Web FPS）；Web `tests/web_enemies.cjs` 驗證真實觸控操作和 M05 v2 存檔接續。使用 `POPO_PERF_MIXED=1 POPO_BASELINE_VERSION=0.5.0 POPO_WEB_VERSION=0.6.0 node tests/web_perf_compare.cjs` 對照 M05 正式資源、M06 普通及混合菁英。


## M07 大型地下城

起始畫面「探索地下城」或上方「地下城地圖」（PC M 鍵）可選灰燼墓穴／沉鐘聖堂／腐晶深窟及三階難度。新冒險使用新 Seed；固定 Seed 練習可輸入或調整 Seed，不給正式獎勵。大型地圖效能模式使用固定 Seed 並從最大一般敵群房開始，免傷、不掉寶。小地圖點擊展開完整地圖，顯示探索、印記、剩餘敵數、寶箱與出口。到達寶箱／祭壇中心互動；完成三個印記房打開守衛閘門，擊敗守衛後在完整地圖按完成冒險並結算，或繼續探索。

Godot 4.7.2：`godot --headless --script tests/m07.gd`（324 組 Seed、九種主題／難度、獎勵、容量及經典模式）；`godot --headless --script tests/m07_perf.gd`（無渲染固定步數 CPU）。Web：`POPO_WEB_VERSION=0.7.0 node tests/web_dungeon.cjs`（觸控模式）；既有效能比較見 `tests/web_perf_compare.cjs`。正式版本與限制見 HANDOFF.md。

## M08 寶石

戰鬥測試場 → 寶石構築台 → 試玩流派，可循環套用 12 套配置。試玩全 70 顆不寫入正式收藏。正式遊戲透過戰利品解鎖。Godot 4.7.2：`godot --headless --script tests/m08.gd`，CPU 壓力 `tests/m08_perf.gd`；Web：`POPO_WEB_VERSION=0.8.0 node tests/web_m08.cjs`。
