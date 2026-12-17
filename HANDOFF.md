# M07 交接

- 《餘燼地窖》v0.7.0，Godot 4.7.2、Compatibility、橫向手機、單執行緒 Web。首頁「探索地下城」或上方「地下城地圖」（PC M 鍵）選主題、難度、新 Seed／固定 Seed。經典三波、戰鬥測試場及 25／50／100、混合菁英入口不改。
- 程序地圖 `game/procedural_map.gd`：8～12 房、主路＋分支＋迴路，三種主題，60～90 正式敵人分房首次啟用；三印記開守衛房，擊敗守衛後可繼續探索或從地圖結算。寶箱與祭壇進房中心單次觸發，伏擊清完一次獎勵，固定 Seed／大型效能無正式獎勵。未結算探索局不跨重整保存，已入待領的戰利品照常持久保存。
- `game/arena.gd` 保留經典格及新地圖共用流向格與空間分桶；遠敵 25 單位外停止完整 AI；`game/procedural_art.gd` 分區 MultiMesh、共用 KayKit 圖集與模型、低牆避免遮人。13 個 KayKit CC0 GLB 與五種原創低多邊形物件，來源、授權、SHA 見 ASSET_CREDITS.md。Kenney Cave Kit 未取得可靠下載，使用上述替代素材。
- M02～M06 戰鬥規則、8 怪物、8 詞綴、三難度、裝備及寶石 ID、`equipment_v2.json`／`gem_builds_v2.json` 不改 schema。正式冒險開始前預留 96 個待領空位（90 敵＋寶箱及最多五次伏擊；原 192 總上限不改），防止地圖放大遺失戰利品；原 17 次稀有保底保持。
- 本機 Godot 4.7.2 七套 **1,771 項、0 失敗**（81／109／93／71／62／79／1,276）。M07 324 組 Seed、三主題×三難度、實際格移動與戰鬥傷害流程、守衛、探索、獎勵及存檔。Chromium 八套 Web 回歸全通過，包含 M07 入口、觸控、三種主題與難度、指定 Seed、練習及經典壓測；實際 M06 v2 存檔接續及待領立即重整／單次領取通過。完整測試及部署紀錄見 docs/DEVLOG.md，原始效能樣本見 docs/M07_PERF.json。
- M08 由 `game/gems.gd`、`game/catalog.gd`、`game/combat.gd` 與既有寶石 UI 接續大型寶石擴充；保留程序地圖與經典回歸。M10 再做完整 Boss。iPhone 真機效能尚未驗證；Notion 以名稱及 repository 搜尋仍未找到對應專案頁。
- 正式 Pages v0.7.0 已核對 [ffad8d2](https://github.com/Lucypigr/Popo-2026-6.2/commit/ffad8d21f3eea6200eb14424f3cd269b5695b94d)，[CI #50027762891](https://github.com/Lucypigr/Popo-2026-6.2/actions/runs/50027762891) verify／deploy 都成功，CI 七套 1,771 項全過。正式 `version.txt` 回傳該 SHA，下載實際正式匯出至測試 HTTP origin，Chromium 再跑 M07 Web 觸控完整測試（新 Seed、指定 Seed、通道、三主題／難度、效能及返回經典）全通過。
