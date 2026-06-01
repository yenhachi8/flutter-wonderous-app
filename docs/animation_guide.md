# Wonderous 動畫系統學習指南

這份文件依「從簡到難」的順序，帶你理解 Wonderous 的動畫是怎麼做的。
每個章節都附上對應的實際檔案位置，方便對照閱讀。

---

## 目錄

1. [基本概念：動畫的兩種驅動方式](#1-基本概念動畫的兩種驅動方式)
2. [flutter_animate — 最常用的進場動畫](#2-flutter_animate--最常用的進場動畫)
3. [AnimationController — 手動控制動畫](#3-animationcontroller--手動控制動畫)
4. [插圖系統：三層 Stack 架構](#4-插圖系統三層-stack-架構)
5. [IllustrationPiece — 視差 + 進場合一](#5-illustrationpiece--視差--進場合一)
6. [手勢驅動動畫 — 上滑視差](#6-手勢驅動動畫--上滑視差)
7. [粒子系統 — 收藏品爆炸效果](#7-粒子系統--收藏品爆炸效果)
8. [細節技巧整理](#8-細節技巧整理)

---

## 1. 基本概念：動畫的兩種驅動方式

在整個專案裡，動畫只有兩種驅動來源：

| 驅動方式 | 說明 | 專案使用場景 |
|---|---|---|
| **時間驅動** | 動畫跟著時間自動播放 | UI 進場、插圖切換 |
| **手勢驅動** | 動畫值跟著手指位置即時更新 | 主畫面上滑視差 |

理解這個區別，後面所有動畫都會更容易看懂。

---

## 2. flutter_animate — 最常用的進場動畫

### 套件位置
- 套件：`flutter_animate`
- 使用範例：`lib/ui/screens/collectible_found/collectible_found_screen.dart`

### 核心用法

在任何 widget 後面加上 `.animate()`，再鏈接效果：

```dart
// 最簡單的用法：淡入 + 從下方滑入
AppBtn.from(text: '查看收藏', ...)
  .animate()
  .fadeIn(delay: 300.ms)
  .move(begin: Offset(0, 50), duration: 300.ms, curve: Curves.easeOutCubic);
```

### 常用效果

```dart
widget
  .animate()
  .fadeIn(duration: 300.ms)          // 淡入
  .fadeOut()                          // 淡出
  .scale(begin: Offset(.3, .3))       // 從 30% 縮放到 100%
  .move(begin: Offset(0, 50))         // 從下方 50px 滑入
  .swap(                              // 播放完後替換成另一個 widget
    delay: 1050.ms,
    builder: (_, __) => OtherWidget(),
  );
```

### delay 讓動畫有節奏感

```dart
// collectible_found_screen.dart — 每個元素錯開出現
_buildTitle(..., delay: t * 1.5),  // 標題稍後出現
_buildTitle(..., delay: t * 2),    // 副標題再更晚出現
AppBtn(...).animate().fadeIn(delay: t),  // 按鈕最後出現
```

這個「stagger（錯開）」技巧讓畫面看起來有層次，不會所有東西同時蹦出來。

### 完全自訂：`.custom()`

當內建效果不夠用，用 `custom` 拿到 0.0 → 1.0 的進度值自己算：

```dart
Animate().custom(
  duration: t * 5,
  builder: (context, ratio, child) {
    // ratio 是 0.0 → 1.0
    // 可以用 ratio 控制任何屬性，例如漸層的半徑
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          stops: [0.2, 0.25 + ratio * 0.5],  // 漸層隨時間擴張
        ),
      ),
    );
  },
)
```

### 效能注意：不必要時避免 Opacity widget

```dart
// 避免這樣（多一層 Opacity widget，有效能成本）
Opacity(opacity: ratio, child: Text(...))

// 改成直接改顏色的 alpha（效能更好）
Text(text, style: style.copyWith(color: color.withValues(alpha: ratio)))
```
> 見 `collectible_found_screen.dart` `_buildTitle()` 的注解

---

## 3. AnimationController — 手動控制動畫

### 使用場景
當需要精確控制「動畫何時正播、倒播、暫停」，就用 `AnimationController`。

### 基本樣板

```dart
// 1. mixin 提供 vsync
class _MyState extends State<MyWidget> with SingleTickerProviderStateMixin {

  // 2. 建立 controller
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 300),
  )..addListener(() => setState(() {}));  // 每幀重建 UI

  @override
  void dispose() {
    _anim.dispose();  // 3. 一定要 dispose，否則記憶體洩漏
    super.dispose();
  }
}
```

### 正播 / 倒播

```dart
_anim.forward();          // 0 → 1
_anim.reverse();          // 1 → 0
_anim.forward(from: 0);   // 從 0 開始正播（重置後播放）
_anim.reverse(from: 1);   // 從 1 開始倒播
```

### 在 Wonderous 中的實際使用

```dart
// wonder_illustration_builder.dart
// 當奇觀切換時，舊的倒播消失，新的正播出現
void didUpdateWidget(...) {
  if (isShowing != oldWidget.config.isShowing) {
    isShowing ? anim.forward(from: 0) : anim.reverse(from: 1);
  }
}
```

### AnimatedBuilder — 高效重建

比 `addListener(() => setState({}))` 更好的方式：
只重建需要更新的部分，不重建整個 widget tree。

```dart
AnimatedBuilder(
  animation: _anim,
  builder: (context, child) {
    return Opacity(opacity: _anim.value, child: child);
  },
  child: ExpensiveWidget(),  // 這個不會每幀重建
)
```

---

## 4. 插圖系統：三層 Stack 架構

### 相關檔案
- `lib/ui/wonder_illustrations/common/wonder_illustration_builder.dart`
- `lib/ui/wonder_illustrations/common/wonder_illustration_config.dart`
- `lib/ui/wonder_illustrations/taj_mahal_illustration.dart`（以泰姬瑪哈陵為例）

### 架構概念

每個奇觀插圖分成三層，疊在 Stack 裡：

```
Stack
├── bgBuilder  背景層：天空顏色、噪點紋理、太陽/月亮
├── mgBuilder  中景層：建築主體
└── fgBuilder  前景層：植物、裝飾物
```

三層共享同一個 `AnimationController`，各自決定怎麼用這個動畫值。

### WonderIllustrationConfig — 控制哪些層顯示

不同頁面只需要部分層次，用 Config 控制：

```dart
// 主畫面：只要中景
WonderIllustrationConfig.mg(isShowing: true, zoom: .05 * swipeAmt)

// 主畫面：只要背景
WonderIllustrationConfig.bg(isShowing: _isSelected(wonderType))

// 主畫面：只要前景
WonderIllustrationConfig.fg(isShowing: true, zoom: .4 * swipeAmt)
```

這樣同一個 `WonderIllustration` widget 就能在不同情境重複使用。

### 實際的插圖組裝（以泰姬瑪哈陵為例）

```dart
// taj_mahal_illustration.dart
List<Widget> _buildBg(BuildContext context, Animation<double> anim) {
  return [
    FadeColorTransition(color: fgColor, animation: anim),  // 背景色淡入
    IllustrationTexture(...),                               // 噪點紋理
    IllustrationPiece(fileName: 'sun.png', ...),           // 太陽
  ];
}

List<Widget> _buildMg(BuildContext context, Animation<double> anim) {
  return [
    IllustrationPiece(fileName: 'taj-mahal.png', ...),     // 建築
    IllustrationPiece(fileName: 'pool.png', ...),          // 水池倒影
  ];
}

List<Widget> _buildFg(BuildContext context, Animation<double> anim) {
  return [
    IllustrationPiece(fileName: 'foreground-left.png', zoomAmt: .25, ...),
    IllustrationPiece(fileName: 'foreground-right.png', zoomAmt: .25, ...),
  ];
}
```

---

## 5. IllustrationPiece — 視差 + 進場合一

### 相關檔案
- `lib/ui/wonder_illustrations/common/illustration_piece.dart`

### 設計目標

把以下三件事合併到一個 widget，用同一個 `Transform` 處理：

1. **進場動畫**：從某個位置/縮放飛入
2. **持續視差**：使用者上滑時同步放大
3. **響應式位移**：螢幕寬度變大時水平移動

### 關鍵參數

```dart
IllustrationPiece(
  fileName: 'foreground-left.png',

  // 進場動畫
  initialOffset: Offset(-40, 60),  // 從左下方 (-40, 60) 飛入到 (0, 0)
  initialScale: .9,                 // 從 90% 縮放進場到 100%

  // 持續視差（上滑時）
  zoomAmt: .25,       // 上滑到底時，這個元素會放大 25%

  // 定位
  alignment: Alignment.bottomLeft,
  heightFactor: .6,   // 高度是父容器的 60%
  offset: Offset(0, 0),              // 固定偏移
  fractionalOffset: Offset(-.3, 0),  // 相對於自身寬度的偏移

  // 響應式
  dynamicHzOffset: 100,  // 螢幕每多 1100px 寬，水平移動 100px
)
```

### 內部計算邏輯

```dart
// illustration_piece.dart 核心邏輯（簡化）
final curvedAnim = Curves.easeOut.transform(anim.value);  // 套用緩動曲線

// 進場偏移：anim = 0 時完全在 initialOffset，anim = 1 時在 (0,0)
Offset finalTranslation = widget.initialOffset * (1 - curvedAnim);

// 加上靜態偏移
finalTranslation += widget.offset;

// 加上響應式水平偏移
final dynamicAmt = ((screenWidth - 400) / 1100).clamp(0, 1);
finalTranslation += Offset(dynamicAmt * widget.dynamicHzOffset, 0);

// 最終套用
Transform.translate(
  offset: finalTranslation,
  child: Transform.scale(
    // 進場縮放 + 視差縮放 疊加
    scale: 1 + (widget.zoomAmt * config.zoom) + introZoom,
    child: image,
  ),
)
```

---

## 6. 手勢驅動動畫 — 上滑視差

### 相關檔案
- `lib/ui/screens/home/_vertical_swipe_controller.dart`
- `lib/ui/screens/home/wonders_home_screen.dart`

### 核心概念

手勢驅動動畫不是「播放一段動畫」，而是把手指的位置**直接映射成動畫值**：

```
手指往上移動 150px → swipeAmt = 1.0 → 觸發跳頁
手指放開未達閾值  → swipeAmt 反彈回 0.0
```

### _VerticalSwipeController 設計

```dart
// 核心狀態
final swipeAmt = ValueNotifier<double>(0);  // 0.0 ~ 1.0

// 手指移動時
void handleVerticalSwipeUpdate(DragUpdateDetails details) {
  double value = (swipeAmt.value - details.delta.dy / 150).clamp(0, 1);
  swipeAmt.value = value;
  if (swipeAmt.value == 1) onSwipeComplete();  // 達到閾值，跳頁
}

// 手指放開未達閾值，用 AnimationController 做「彈回」效果
void handleVerticalSwipeCancelled() {
  swipeReleaseAnim.duration = swipeAmt.value.seconds * .5;
  swipeReleaseAnim.reverse(from: swipeAmt.value);  // 從目前位置倒播回 0
}
```

### UI 層訂閱 swipeAmt

用 `buildListener` 包裝兩層 `ValueListenableBuilder`，任何地方都能拿到最新的 swipeAmt：

```dart
_swipeController.buildListener(
  builder: (swipeAmt, isPointerDown, child) {
    // swipeAmt 是 0.0 ~ 1.0，直接用來驅動各種效果
    return WonderIllustrationConfig.fg(
      zoom: .4 * swipeAmt,  // 前景：滑動越多放大越多（視差）
    );
  },
)
```

### 多個 UI 元素同時響應同一個 swipeAmt

```dart
// 前景插圖放大
WonderIllustrationConfig.fg(zoom: .4 * swipeAmt)

// 背景漸層變深
alpha: .5 + swipeAmt * .20

// 底部白色圓角矩形逐漸展開
heightFactor: .5 + .5 * (1 + swipeAmt * 4)

// 底部白色圓角矩形逐漸出現
opacity: swipeAmt * .5
```

這就是「視差效果」的本質：**一個值，驅動多個層次，每層乘以不同係數**。

---

## 7. 粒子系統 — 收藏品爆炸效果

### 相關檔案
- `lib/ui/screens/collectible_found/widgets/_celebration_particles.dart`
- 套件：`particle_field`

### 核心概念

粒子系統每一幀都執行一個 `onTick` 回呼，你在裡面：
1. **新增**粒子（剛出生的粒子）
2. **更新**現有粒子的位置
3. **移除**太老的粒子

```dart
ParticleField(
  onTick: (controller, elapsed, size) {
    List<Particle> particles = controller.particles;

    // 根據經過時間計算整體透明度（漸漸消失）
    controller.opacity = Curves.easeOutExpo.transform(
      max(0, 1 - elapsed.inMilliseconds / fadeMs),
    );

    // 新增粒子：從圓心向外爆炸
    while (--addCount > 0) {
      final double angle = rnd.getRad();  // 隨機角度
      particles.add(Particle(
        x: cos(angle) * d,   // 初始位置（圓周上）
        y: sin(angle) * d,
        vx: cos(angle) * v,  // 速度（向外）
        vy: sin(angle) * v,
      ));
    }

    // 更新 + 移除舊粒子
    for (int i = particles.length - 1; i >= 0; i--) {
      if (particles[i].age > 40) particles.removeAt(i);
    }
  },
)
```

### 為什麼用 `RepaintBoundary` 包住？

粒子每幀都在重繪，用 `RepaintBoundary` 讓它形成獨立的渲染層，避免觸發父層的重繪：

```dart
return Positioned.fill(
  child: RepaintBoundary(  // ← 隔離重繪範圍
    child: ParticleField(...),
  ),
);
```

---

## 8. 細節技巧整理

### RepaintBoundary — 效能隔離

任何高頻率更新的 widget，都應該用 `RepaintBoundary` 包住：

```dart
// animated_clouds.dart
return RepaintBoundary(
  child: ClipRect(
    child: AnimatedBuilder(...),
  ),
);
```

### AlwaysStoppedAnimation — 關閉動畫的統一介面

當需要「不動畫，直接顯示最終狀態」，傳入 `AlwaysStoppedAnimation(1)` 而非做條件判斷：

```dart
// wonder_illustration_builder.dart
Animation<double> animation = widget.config.enableAnims
  ? anim                          // 正常動畫
  : AlwaysStoppedAnimation(1);    // 直接顯示終態，不播放
```

### maybeAnimate() — 統一的動畫開關

專案自訂的 extension，當全域設定關閉動畫時自動跳過：

```dart
// animate_utils.dart
extension MaybeAnimateExtension on Widget {
  Animate maybeAnimate(...) => $styles.disableAnimations
    ? NeverAnimate(child: this)  // 直接顯示，跳過動畫
    : Animate(..., child: this);
}

// 使用
Stack(...).maybeAnimate().fadeIn()
```

### Curves — 緩動曲線選擇指南

| Curve | 感覺 | Wonderous 使用場景 |
|---|---|---|
| `Curves.easeOut` | 快入慢出，自然 | 插圖進場（`IllustrationPiece`） |
| `Curves.easeOutCubic` | 比 easeOut 更明顯 | 按鈕滑入（`collectible_found_screen`） |
| `Curves.easeOutExpo` | 快速衝入後急停 | 圖片縮放進場、粒子透明度 |
| `Curves.easeInExpo` | 慢速離開後加速 | 收藏品圖示縮放離場 |

---

## 學習建議

按這個順序閱讀原始碼效果最好：

1. `lib/ui/screens/collectible_found/collectible_found_screen.dart`
   → 學 `flutter_animate` 的各種用法

2. `lib/ui/wonder_illustrations/common/wonder_illustration_builder.dart`
   → 學 `AnimationController` 的生命週期管理

3. `lib/ui/wonder_illustrations/common/illustration_piece.dart`
   → 學如何把多個動畫效果合併成一個 Transform

4. `lib/ui/screens/home/_vertical_swipe_controller.dart`
   → 學手勢驅動動畫的架構設計

5. `lib/ui/screens/collectible_found/widgets/_celebration_particles.dart`
   → 學粒子系統的每幀更新模式
