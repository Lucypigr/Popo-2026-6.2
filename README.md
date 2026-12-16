# 餘燼地窖

原創暗黑奇幻 ARPG。《餘燼地窖》是 M01 原型的暫定名稱。v0.2.0 可探索三個連通戰鬥區，打完三波敵人並收集餘燼與治療掉落。

| 平台 | 操作 |
| --- | --- |
| PC | 點選「進入地窖」後，WASD 或方向鍵移動、滑鼠瞄準、左鍵普攻、Q 火魂彈、E 霜刃、R 雷鳴 |
| 橫向手機 | 點選「進入地窖」後，在左下方按住並拖曳即可移動，右側四個技能。點按自動瞄準，按住並拖曳後放開可手動瞄準 |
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
