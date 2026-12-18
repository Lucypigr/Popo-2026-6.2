# M08.1 交接

- 《餘燼地窖》延續正式 M08 v0.8.0 [2661d56](https://github.com/Lucypigr/Popo-2026-6.2/commit/2661d5615a1762bbd1789afca363e26f8336b862)，基準 main c9e8fe9。Godot 4.7.2、Compatibility、手機橫向、單執行緒 Web。M08.1 v0.8.1 為本批美術與渲染升級，本批已驗收並正式發布。
- 本次入口：效能測試 → 戰鬥測試場：上方 1/30 技能名稱與左右切換可直接施放任一寶石；左側原木樁與靶群、右側八怪物與菁英仍可測試，正式收藏不變。寶石構築台 30 主動／40 輔助、3 槽 4 插孔 3 預設、12 流派、試玩搜尋及既有掉寶；v2 存檔不變。
- `game/visual_fx.gd` 共用 28 透明遮罩、6 個 8 格 flipbook，`game/combat.gd` 套用於施放／軌跡／命中／範圍／部署，原數值／事件預算 12/4、6 召喚／3 圖騰／8 陷阱／24 場域／96 投射物原封不動。`actor.gd` 真實蜘蛛 rig、弓手十字弓、骸骨練習靶；`stage_art.gd`、`procedural_art.gd` 與 `loot_field.gd` 資料／場景引用；低畫質依敵群 0.86／0.78／0.70、8 個粒子，移除即時四燈及批次牆地。
- 新增 19 GLB／37 PNG，11 上游下載檔來源固定且雜湊核對，57 運行檔含授權可由 `tools/fetch_m081_art.py` 驗證，作者／授權與改造見 ASSET_CREDITS.md，完整美術盤點及未替換項見 `docs/M081_ART_AUDIT.md`。非最終 M14 美術：沒有所有穿戴裝備逐件更換模型、所有 30 技能專屬定製動畫，晶礦為改造石筍；保留危險預警及資源缺失 fallback。真機驗證仍待進行。
- 完整原生九套 2,365 項（原 2,267 及 98 本次專屬），全部通過；原 M08 30 主動、40 輔助、12 流派與掉寶及存檔相容仍通過。手機尺寸實際 Web 30 技能逐一施放、八怪物生成、三主題與探索觸控通過。詳細 Web 與效能見 DEVLOG／M081_PERF.json。25/50/100 普通 Web FPS 6.15/4.92/3.32 → 7.33/5.39/3.92；召喚壓力 5.86/5.11/3.43 → 7.09/5.87/4.22。固定 Seed 7072026 三主題起始及實戰對照通過。低畫質 100 敵早期 0.86 比例退步 25.9%，自適應改為原版 0.70 後兩次配對 M08/M08.1 為 5.89/5.18 及 5.52/5.30，仍約 4–12% 退步但無先前大幅下降。
- 下一步：玩家重點驗證 iPhone 低/高畫質、毒獸輪廓及技能特效。若需更大幅的角色與場景藝術重製，優先解決上表未替換項，不以資料數量代替藝術品質；M09 再續天賦樹，先讀 combat_stats、gear、gems、dungeon、overlay，M10 Boss。Notion 未找到可確認是 Popo-2026-6.2 的專案頁，未寫入其他專案。
- 正式發布 commit [e1d8027](https://github.com/Lucypigr/Popo-2026-6.2/commit/e1d8027e2ebd7a57016ed22b8c4d1eb84d97c876)，[Actions #50099227316](https://github.com/Lucypigr/Popo-2026-6.2/actions/runs/50099227316) verify、Web export、deploy 全部成功。正式 [遊戲](https://lucypigr.github.io/Popo-2026-6.2/) version.txt 已核對；正式 HTTP 匯出檔下載後實際 Chromium 觸控重測技能預覽、解析比例、寶石試玩及召喚命中／重整隔離均成功。沙盒無法直接連正式 URL 開啟 Chromium（ERR_EMPTY_RESPONSE），以實際正式匯出檔本地 HTTP 測試替代；iPhone 真機未驗。


## 2026-12-18｜M08.2 VFX pilot（開發中，不是發布版）
分支 `dev/m082-vfx`，素材及五種技能接線 commit `796a6a8`。Actions `50287871377` 進行 Godot 4.7.2 完整回歸、單執行緒 Web、五種技能錄影及同環境效能比較。來源與缺口見 `docs/M082_PILOT.md`。先核對 Artifact 並檢視動態畫面；只有五種代表技能通過視覺驗收後才擴充其餘 25 種。另以隔離專案測試 Effekseer 原生 Web 相容性。main 與正式站未變更。

### M08.2 pilot verification update
`50287871377` 成功：2365 項既有回歸、8 組 atlas 檢查、五技能 Chrome 真實施放與 Web 匯出。Artifact `17222926446` 已下載檢視，畫面未達標，故尚未擴充 30 種或發布。軟體渲染 25/50/100 隻 baseline → pilot FPS：3.05→3.05、2.41→2.36、1.71→1.69。隔離原生 Effekseer run `50288560673`、artifact `17222354099` 實際 Web 火焰渲染成功，必須先解決 CC0 舊專案轉檔（`50288824100` exit 134）；詳細見 `docs/M082_PILOT.md`。下一步：取得完整轉檔診斷、轉出來源素材並逐一核對授權，接入原生播放或預渲染，重新驗證五種畫面。Notion 未找到可唯一確認的對應頁面。
