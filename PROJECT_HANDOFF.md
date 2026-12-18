# 《奶蛋对决》项目接手说明

## 当前方向

本项目由 Godot `trading-card` 模板改造而来，是单人卡牌 Roguelike，不是多人或联网游戏。沿用“开局—交战—精确击杀收集材料—战斗间选奖励/制作卡牌—继续挑战首领—结算并再来”的既有循环。不要重新初始化，不要重写核心规则来追求视觉改动。当前项目名、Godot 项目名和网页加载屏标题已使用“奶蛋对决”，并已选定只显示简体中文；模板里即使仍有英文或联机遗留代码，也不代表用户要求增加在线功能。

## 主题定义

“奶蛋”在这里指近期网络梗语境里的软萌、圆润、拟态蛋形角色；主题应该轻松、夸张、可爱，加入网络梗式短句与“奶油/蛋壳/梗点”等表达，但不能变成奶蛙或厨房奇幻题材。视觉形象采用原创角色，不声称是官方授权素材。已生成图标 `assets/share/favicon.png` 与标题场景图 `assets/share/title-background.png`；24 张卡牌与 4 张首领立绘已替换为原创奶蛋主题插画（玩家卡暖米色背景、敌方卡与首领冷灰紫/深紫红背景），原始生成图与总览在 `.workbuddy/artgen/`（不入库）。

## 先读这些源文件

- `scripts/card_database.gd`：玩家套牌、敌人、遭遇、奖励和配方数据；改名时保留 ID、效果字段与数值，避免打坏存档和规则引用。
- `scripts/card_game.gd`：回合循环、战斗结算、教程、奖励和主要 UI；任何展示用文字优先通过本地化键调整，慎改逻辑。
- `localization/zh-CN.json`：游戏可见简体中文文案。默认只维护这一种语言，不恢复浏览器自动语言选择或英语切换。
- `project.godot`、`web/loading.html`、`game-sharing.json`：项目名、Web 启动和分享素材设置。

## 玩法/工程约束

保留玩家和敌方主厨生命、法力成长、伙伴部署与休眠/攻击、守卫目标限制、法术/伙伴/菜肴类型、携带食材敌人的精准击杀奖励、战斗间卡牌成长、教程、本地排行榜/存档、暂停/重开、现有设置和无障碍行为。主题替换不改变这些内容；遇到 ID、存档或机制不确定时，先检查现有检查脚本与调用点。

本作的 Blueprint 选择了不开在线功能；不要启用数据库、服务端、多人联机、在线排行榜、登录或联网 API。保留并维护上游许可证、`asset-provenance.json`、锁文件与导出元数据；不要提交 `site/`、`dist/`、`.godot/`、凭据或运行缓存。游戏用 Manus Webdev 构建/托管，与本 GitHub 工作副本是不同的交付通道；GitHub 推送不能冒充 Manus 检查点或发布。

## 验证

先运行 `npm run check`；通过后再用 `npm run preview:build` 验证当前托管预览构建。项目模板里的检查应复用，不要建立新测试框架。当前模板的 Web 构建配置输出目录是 `site`，构建命令是 `true`；不要改成普通 Vite/React 项目或把 `dist/` 当托管发布目录。

不依赖 Manus 运行时、直接跑在 Godot 4.7.2 上的验证方式（`GODOT` 为 Godot 可执行文件路径）：

- 规则与数据校验：`"$GODOT" --headless --path . -s test/content_validation_test.gd`（或 `npm run validate:content`，需 Godot 在 PATH）。改卡牌、配方、文案、插画后先跑这个。
- 规则数学单测：`"$GODOT" --headless --path . -s test/battle_rules_test.gd`
- 存档续玩：`"$GODOT" --headless --path . -s test/run_save_test.gd`
- 效果解析器单测（纯状态，无需场景）：`"$GODOT" --headless --path . -s test/card_effect_resolver_test.gd`
- 敌方 AI 单测：`"$GODOT" --headless --path . -s test/enemy_ai_test.gd`
- 其余场景测试在 `test/*_test.gd`，逐个用 `-s` 运行。**输出重定向到文件再读**：本机环境里 Godot 的 stdout 接管道会挂住。
- `leaderboard_client_test.gd` 需要访问排行榜服务地址，离线环境会一直等，跳过。

## 2026-12 结构改动

- `scripts/battle_state.gd`（`NaidanBattleState`）与 `scripts/run_state.gd`（`NaidanRunState`）：战斗内与 run 级状态容器，纯数据。`card_game.gd` 里每个字段都保留为转发属性（`var player_health: int: get: return _battle.player_health …`），所以所有既有调用点（含测试）不用改。
- `scripts/card_effect_resolver.gd`（`NaidanCardEffectResolver`）：战斗结算层。效果分发（`resolve_nontarget_card` / `resolve_targeted_spell` / `resolve_on_play`）、伤害/治疗/护甲/抽牌/疲劳、召唤、战斗互换、收割、传说引擎、Boss 狂暴都在这里，直接读写 `NaidanBattleState`/`NaidanRunState`。演出/文案/调参/随机走 `host`（游戏里是 `card_game`，单元测试里是假宿主）：`t`、`_log`、`_queue_juice_event`、`_consume_tweak_int/float`、`_tweak_int/float`、`_unit_visual_rect`、`_card_visual_rect`、`_ingredient_name`、`_shuffle_gameplay`、`_target_battle_zone`、`_update_run_dish_servings`、`_render_battle`、`_check_end_state`、`_tutorial_complete_action`、`_pending_spell_hand_index`，以及成员 `banner_text/banner_color/screen_name/debug_fast/suppress_juice/juice/pending_action/pending_draw_reveals/enemy_hero_anchor`。`card_game.gd` 里 `_damage_unit` 等 19 个同名函数是一行委托，保留调用点不变。
- `scripts/battle_rules.gd`（`EmberpanBattleRules`）：纯函数规则库与 `CARD_EFFECTS` 效果注册表。**新增卡牌效果** = 在 `CARD_EFFECTS` 加一行 + 在 `card_effect_resolver.gd` 对应分发函数加分支，`content_validation_test.gd` 检查两边是否对上（分支扫描指向解析器，也扫解析器里的 `t("…")` 文案键）。
- `scripts/run_save.gd`（`NaidanRunSave`）：可续玩 run 存档的纯模型（封套、版本迁移链、字段校验与清洗）。`card_game.gd` 在 `_post_render()` 里通过 `_checkpoint_run()` 写入 `user://naidan_run.json`，只在玩家可行动的稳定时刻或厨房/路线界面写；`_finish_run()` 与 `start_new_run()` 会清除它。标题界面有存档时出现「继续对决」（`TitleContinueButton`）。存档损坏/版本不符时拒绝并保留原文件，`has_resumable_run()` / `continue_run()` 不会改写它。
- `scripts/enemy_ai.gd`（`NaidanEnemyAI`）：敌方回合规划。`begin_turn`（加法力、首召唤标记、唤醒场面、mold_monarch 的真菌回复）、`draw_card`（手牌上限、弃牌洗回）、`next_action`（返回下一步 `play` / `attack` 或 `{}`）。`card_game.gd` 的 `_run_enemy_turn` 只负责按步骤 `await`、渲染、查结束。
- `scripts/kitchen_view.gd`（`NaidanKitchenView`）：厨房界面整块拆出的组件，`render(host)` 在宿主 `screen_layer` 上建构并写回 `recipe_anchors` / `reward_anchors` / `pantry_anchor`（果汁坐标不变）。`card_game.gd` 的 `_render_kitchen()` 只剩一行 `_kitchen_view.render(self)`。
- `scripts/battle_hud.gd`（`NaidanBattleHud`）：战斗顶部 HUD（对手手牌/牌库、双方英雄台、回合横幅、法力槽、被动徽章），`render_top_status(host)`；节点仍直接加在宿主 `screen_layer` 上，并写回 `enemy_hero_button/enemy_hero_anchor/player_hero_control/player_hero_anchor`。
- `scripts/battle_field_view.gd`（`NaidanBattleFieldView`）：手牌 `render_hand(host)`、场面 `render_board_row(host, board, friendly)`、玩家牌库 `render_player_deck(host)`；写回 `card_nodes_by_uid` / `unit_nodes_by_uid` / `visual_hand_positions` / `visual_unit_rects`。
- `scripts/overlay_view.gd`（`NaidanOverlayView`）：服务记录对话框（`render_service_history`）与暂停菜单（`render_pause`）。
- `scripts/screens_view.gd`（`NaidanScreensView`）：路线选择（`render_route`）与结算（`render_end`）。
- `scripts/title_view.gd`（`NaidanTitleView`）：标题界面（`render`），含开局动画钩子 `_title_entrance`、继续/开始/本地战绩/设置按钮与焦点游标。
- `battle_hud.gd` 追加 `render_controls(host)`：玩家法力池、英雄技能、结束回合、储藏室托盘、服务记录轨道。
- 节点复用（2026-12-16）：`_clear_ui()` 现在保留带 `persist_screen`/`persist_name` 标记的持久节点；`_add_background`、`_ensure_shade`、`_add_battle_lights`、标题的灯光/粒子/漂移背景在**同一界面重复渲染时复用同一批节点**（不再重建、重启常驻动画），切屏时旧界面持久节点照常释放。测试：`test/screen_reuse_test.gd`。**战斗顶部 HUD 已改为增量更新**：`battle_hud.gd` 的 `render_top_status()` 计算状态签名（遭遇、双方英雄血/甲/法力、横幅文字颜色、对手手牌与牌库数量、布局档位、pending_action、守卫），签名不变就直接复用既有 HUD 节点并只恢复宿主引用，变了才释放重建；HUD 节点带 `persist_name="hud"`。**手牌、场面单位、控制栏、弹层仍是每次全量重建。**
- 增量更新（2026-12-16 续）：`battle_hud.render_top_status`/`render_controls`、`battle_field_view.render_hand`/`render_board_row`/`render_player_deck` 均按状态签名复用节点（签名不变就跳过重建并恢复宿主引用，签名变化才释放重建；`_tag_persistent_since` / `_free_persistent_group` / `_reorder_persistent_group` 保证绘制顺序）。`test/screen_reuse_test.gd` 38 项断言。
- 组件现状：`battle_hud.gd`（HUD 顶部 + 控制栏 + 法力池/能量点）、`battle_field_view.gd`（手牌/场面/牌库）、`kitchen_view.gd`、`screens_view.gd`（路线/结算/路线卡/结算表/传说展示）、`overlay_view.gd`（服务记录/暂停/牌库/设置/规则/本地战绩）、`title_view.gd`。
- 卡牌悬停预览（`show_card_preview`/`hide_card_preview`）与教程 callout（`render_tutorial`）已并入 `overlay_view.gd`，`card_game.gd` 同名函数为一行委托。
- 现状：`card_game.gd` 约 4830 行，保留各界面编排（`_render_battle/_render_kitchen/_render_route/_render_end/_render_current_screen` 等）与通用 UI 构建工具函数（`_button`/`_place`/`_label`/`_style` 等）。
- 组件场景化：六个视图组件均已是 `.tscn` 场景（`scenes/views/*.tscn`，根节点 Node 挂对应脚本），`card_game.gd` 用 `preload("…tscn").instantiate()` 并在 `_ready()` 里 `_install_views()` 作为子节点安装（节点名 KitchenView/BattleHud/BattleFieldView/OverlayView/ScreensView/TitleView）。**控件层**：`scripts/ui_kit.gd`（`NaidanUiKit`）持有全部通用 UI 构建工具（`_place/_place_on/_label/_button/_style/_set_font/_heading/_display_label/_panel/_panel_on/_board_on/_plank_on/_plaque/_place_plaque_on/_hud_readability_plate_on/_place_hud_label_on/_mana_readout/_chalk_rule/_vertical_scrim/_texture/_hud_label/_fit_*` 等共 28 个），不持有游戏状态；宿主只注入 `layer`、`tweak_fn`、`hover_handler`、`press_handler`、`click_handler` 五个钩子。`card_game.gd` 里同名函数均是一行委托；六个组件在 `_install_views()` 时拿到 `kit`，内部全部用 `kit._xxx(...)` / `kit.tweak_float(...)` 构建界面，不再回调宿主的构建函数。**状态绑定层**：`scripts/view_binding.gd`（`NaidanViewBinding`）是组件与游戏之间唯一的接口对象，由 `card_game.gd` 的 `_view_binding()` 创建并 `attach(self)`，在 `_install_views()` 时通过 `view.set("binding", …)` 注入。它暴露组件实际用到的 189 个成员（83 个状态属性 getter/setter + 106 个方法转发，自动按组件引用生成）。六个组件内已**没有 `host` 变量**、不再接收游戏对象，全部读写走 `binding.xxx`。注意：binding 本质是适配/门面层，内部仍转发到 `card_game`。
- 动作所有权开始外移：`scripts/kitchen_controller.gd`（`NaidanKitchenController`）拥有厨房动作实现——`cook_recipe` / `can_cook` / `select_reward` / `skip_reward` / `reveal_reward` / `reveal_all_rewards` / `continue_from_kitchen` / `available_legendary_rewards` / `add_card_to_run`，直接操作 `NaidanRunState`，呈现/流程通过注入的钩子（recipe_anchor / reward_anchor / emit_juice / set_banner / render / route_selection / start_battle / tweak_float / consume_tweak_float）。`card_game.gd` 同名函数是一行委托 `_kitchen()`；`test/kitchen_controller_test.gd` 35 项断言在纯状态上验证。`scripts/settings_controller.gd`（`NaidanSettingsController`）拥有设置状态与开关动作：`motion_mode` / `reduce_motion` / `shake_intensity` / `flash_intensity` / `particle_density` / `sound_muted` / `animation_speed` / `auto_accelerate` / `captions_enabled` 及 `toggle_motion` / `cycle_shake` / `cycle_flash` / `cycle_particles` / `toggle_sound` / `cycle_animation_speed` / `toggle_acceleration` / `toggle_captions` / `intensity_name` / `effective_sound_muted`；`card_game.gd` 的 9 个字段改为转发属性、10 个函数一行委托，钩子注入 apply_live / save / render / set_banner_text / play_sound_cue / tweak_bool。`test/settings_controller_test.gd` 25 项断言。内容校验的文案键扫描已覆盖 `settings_controller.gd` 与 `kitchen_controller.gd`。
`scripts/overlay_controller.gd`（`NaidanOverlayController`）拥有弹层/导航状态与动作：`pause_open` / `settings_open` / `rules_open` / `leaderboard_open` / `deck_overlay_open` / `service_history_open` 及 `open_pause_menu` / `leave_pause_state` / `on_paused_escape_pressed` / `open_pause_settings` / `close_settings` / `resume_game` / `resign_run` / `open_service_history` / `close_service_history` / `open_leaderboard` / `close_leaderboard` / `is_active_run_screen`；`card_game.gd` 6 个字段为转发属性、12 个函数一行委托，钩子注入 screen_name / reset_drag / hide_preview / render_current|battle|title / set_pause_router_active / set_tree_paused / resign_finish / commit_chef_name。`test/overlay_controller_test.gd` 25 项断言。
- **其余动作（战斗流程、路线/结算、标题/开始/继续、教程推进）仍在 `card_game.gd`。**

## 2026-12 难度选择与起手加量

- `scripts/difficulty.gd`（`NaidanDifficulty`）：`easy / normal / hard` 三档预设，默认 `normal`（与原平衡一致）。只改敌方主厨生命 `enemy_health_multiplier`（0.8 / 1.0 / 1.3，与 `enemy.hero_health_multiplier` 连乘）和开局敌方单位 `starting_units_delta`（-1 / 0 / +1，加到 `enemy.starting_units`）；**不改每回合出牌数量**（`enemy.cards_per_turn` 始终 3，无 `cards_per_turn_delta`），玩家规则、套牌和可出牌数量在所有难度下相同。`adjusted_opening_hand()` 把 5 张起手牌放大 50%（5 × 1.5 = 7.5 → 8，正好等于手牌上限）。
- 起手牌：`gameplay.opening_hand_size` 调参默认改为 `NaidanDifficulty.adjusted_opening_hand()`（8），`card_game.opening_hand_size()` 返回含调参的下一场起手数，标题提示区显示。
- 状态与存档：`NaidanRunState.difficulty` + `card_game.difficulty` 转发属性；`set_difficulty()` 写入 `emberpan_card_stats.json` 的 `difficulty`；run 快照带 `difficulty`，`RUN_SAVE.SCHEMA_VERSION` 升到 2，`MIGRATIONS = {1: 2}`（v1 存档经 `_upgrade` 补 `difficulty = normal` 后仍可续玩），`restore()` 会把未知难度归一到 `normal`。
- 界面：标题界面 START 木牌下方新增「难度：当前」标题 + 三枚木牌（`TitleDifficultyEasyButton / TitleDifficultyNormalButton / TitleDifficultyHardButton`，meta `difficulty_selected`）+ 一行预设说明与当前起手张数；点击只原地刷新（不重建标题，焦点保留）。暂停菜单提示行追加「· 难度：当前」。
- 测试：新增 `test/difficulty_test.gd`（52 项：预设数学、标题选择/刷新、三档敌方开局数值与恒定每回合 3 次出牌上限、起手 8 张、快照恢复难度）；`run_save_test.gd` 补难度往返/v1 迁移断言；`card_battle_juice_system_test.gd`、`exported_runtime_test.gd`、`tutorial_system_test.gd` 的起手张数断言改为 8（前者在验证暗牌抽取前先腾出一个手牌位）。全套 22 项测试通过（`leaderboard_client_test` 需联网照旧跳过）。

## 2026-12 任意屏幕尺寸：保持 16:9 比例 + 背景延伸

- `project.godot`：`[display]` 保留 `window/stretch/aspect="expand"`（canvas_items、基准 1280×720）。逻辑视口覆盖整个窗口；游戏主体不拉伸，仍按 1280×720 等比缩放。
- `scripts/battle_layout.gd`：`_calculate_safe_canvas()` 恢复原 16:9 等比居中（删除 `DESIGN_ASPECT` 后已还原）；`screen_layer` 等比缩放居中，多余空间不再留黑边。
- `scripts/card_game.gd`：新增 `backdrop_layer`（CanvasLayer，layer=-1）+ `backdrop_extension`（全窗口 TextureRect，`STRETCH_KEEP_ASPECT_COVERED`，`IGNORE` 鼠标）与 `BACKDROP_EXTENSION_SHADER`（13 次采样的柔化模糊、不透明覆盖）；`_add_background()` 每次换背景时经 `_sync_backdrop_extension()` 同步同一张图并按背景色 ×0.5 压暗，使 16:9 画布外的区域显示同场景的虚化延伸。
- `scripts/web_safe_area.gd`：`read_insets()` 按 expand 的统一缩放换算（不再做 letterbox 偏移），抽出纯函数 `insets_from_css(css_size, design_size, css_insets)`。
- 教程提示层在完整逻辑视口坐标系工作，`tutorial_system_test.gd` 顶部提示断言改为相对 `safe_bounds.position.y`。
- 测试：`battle_layout_test.gd` 安全画布恢复 16:9 且居中，新增背景延伸层（层序、初始/战斗贴图跟随、模糊材质、不拦截输入）与 web 安全区换算断言。实测 1024×768（4:3）、1280×800（16:10）、1600×720（20:9）：主体等比居中无变形，两侧/上下由同场景虚化背景延伸铺满；全套 22 项 Godot 测试通过。

## 2026-12 资源分包加载（首屏提速）

- `scripts/content_packs.gd`（自动加载 `ContentPacks`）：把资源分为核心、`content`、`audio` 三层。核心包内只有脚本、字体、标题/启动画面与设置 UI；打开标题后先 `prefetch()` 再按需 `ensure_all()` 挂载 `content`（卡牌/战斗/厨房/果汁/教程/HUD 美术）与 `audio`（BGM/SFX/配音）。
  - 与主包同包运行时（编辑器、未拆分的整包导出）通过探针判断资源已内嵌，状态直接为已加载，行为与旧版一致。
  - 原生运行：从 `NAIDAN_PACK_DIR` 或 `res://packs/` / 可执行文件旁 `packs/` 挂载；Web：`HTTPRequest` 拉取 `packs/content.pck`、`packs/audio.pck` 写入 `user://packs/` 后 `load_resource_pack` 挂载，并上报真实字节进度。
- `scripts/card_database.gd`：`ART` 预加载字典改为 `ART_PATHS` + `_art_cache` 按需 `load()` 缓存；新增 `art_ids()`、`clear_art_cache()`；未挂载时直接返回 `null` 不刷报错。
- `scripts/juice_director.gd`：`BGM_STREAM`/`SFX_STREAMS`/`VOICEOVER_STREAMS` 改为路径表 + `sfx_stream()/voiceover_stream()/bgm_stream()` 懒加载缓存；`refresh_audio()` 在音频包到达后补挂 BGM。
- `scripts/card_game.gd`：新增 `request_start_new_run()`、`request_continue_run()`、`request_open_leaderboard()`，对局入口经分包门禁（显示进度、失败可重试）；标题右下显示后台载入状态；教程插图在内容包到达后刷新；`view_binding.gd` 与标题按钮改走这些入口。
- `export_presets.cfg`：保留 `Web` 预设为精简核心包；新增 `WebContentPack`、`WebAudioPack`（`runnable=false`）。`package.json` 的 `export` 会依次导出 `dist/index.html`、`dist/packs/content.pck`、`dist/packs/audio.pck`（三份 `pck` 必须放在同一站点的 `index.html` 与 `packs/` 目录下）。核心包必须保留 `assets/template/cardgame/loading/emberpan-loading.png`（`boot.gd` 预加载）、`title_kitchen.webp`（标题背景）与 `assets/template/ui/*`。
- 实测导出：核心约 14.8MB、content 约 16.2MB、audio 约 8.0MB（拆分前整包约 37MB）；原生挂载验证标题→点击开始→战斗正常，教程插图/BGM 在分包到达后可用。Web 端分包拉取路径未在真实浏览器中验证。
- 测试：新增 `test/content_packs_test.gd`；`test/juice_runtime_test.gd` 改为验证懒加载音频流；全套 22 项通过（`leaderboard_client_test` 仍需联网跳过）。注意 `card_game.gd` 不要直接写 `ContentPacks.xxx` 全局标识符（`boot_loading_test.gd` 以 `-s` 方式编译依赖脚本时识别不到自动加载名），统一经 `_packs()` 动态获取。

## 背景资料

“奶蛋”的外部主题参考与限制记录在 [`docs/theme-references.md`](docs/theme-references.md)。资料仅支持软萌拟态蛋形的主题概念，不构成官方授权声明。
