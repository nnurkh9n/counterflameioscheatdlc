// CFMenu.mm - floating button + tabbed panel + ESP overlay.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>

#include "CFMenu.hpp"
#include "CFConfig.hpp"
#include "CFRegistry.hpp"
#include "CFFeatures.hpp"
#include "CFRuntime.hpp"

#include <cmath>
#include <cstring>

using namespace cf;

// ---------------------------------------------------------------- styling

static UIColor* Accent()   { return [UIColor colorWithRed:0.23 green:0.51 blue:0.96 alpha:1]; }
static UIColor* CardBg()   { return [UIColor colorWithWhite:1.0 alpha:0.045]; }
static UIColor* CardEdge() { return [UIColor colorWithWhite:1.0 alpha:0.07]; }
static UIColor* TextMain() { return [UIColor whiteColor]; }
static UIColor* TextDim()  { return [UIColor colorWithWhite:0.55 alpha:1]; }

static UILabel* MakeLabel(NSString* text, CGFloat size, UIColor* color, UIFontWeight weight) {
    UILabel* l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    l.numberOfLines = 1;
    return l;
}

static UIView* Card(NSString* title, CGFloat width) {
    UIView* v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 0)];
    v.backgroundColor = CardBg();
    v.layer.cornerRadius = 10;
    v.layer.borderWidth = 1;
    v.layer.borderColor = CardEdge().CGColor;
    UILabel* t = MakeLabel([title uppercaseString], 10, TextDim(), UIFontWeightSemibold);
    t.frame = CGRectMake(12, 8, width - 24, 14);
    [v addSubview:t];
    return v;
}

static UIView* AddRowTo(UIView* card, UIView* row, CGFloat* y, CGFloat width) {
    row.frame = CGRectMake(0, *y, width, row.frame.size.height);
    row.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [card addSubview:row];
    *y += row.frame.size.height;
    return row;
}

static void AppendCard(UIScrollView* sv, UIView* card) {
    CGFloat offset = 10;
    for (UIView* v in sv.subviews) offset = MAX(offset, CGRectGetMaxY(v.frame) + 10);
    card.frame = CGRectOffset(card.frame, 0, offset);
    [sv addSubview:card];
    sv.contentSize = CGSizeMake(sv.bounds.size.width, CGRectGetMaxY(card.frame) + 16);
}

// ---------------------------------------------------------------- rows

static UIView* ToggleRow(CGFloat width, NSString* title, BOOL on, void (^cb)(BOOL)) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 42)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, width - 80, 42);
    [row addSubview:l];

    UISwitch* sw = [[UISwitch alloc] initWithFrame:CGRectMake(width - 62, 6, 51, 31)];
    sw.onTintColor = Accent();
    sw.on = on;
    sw.transform = CGAffineTransformMakeScale(0.78, 0.78);
    sw.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [sw addAction:[UIAction actionWithHandler:^(UIAction* a) {
        if (cb) cb(((UISwitch*)a.sender).isOn);
    }] forControlEvents:UIControlEventValueChanged];
    [row addSubview:sw];
    return row;
}

static UIView* SliderRow(CGFloat width, NSString* title, float minV, float maxV, float value,
                         NSString* (^fmt)(float), void (^cb)(float)) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 56)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, width - 100, 24);
    [row addSubview:l];

    UILabel* val = MakeLabel(fmt ? fmt(value) : @"", 11, TextDim(), UIFontWeightMedium);
    val.textAlignment = NSTextAlignmentRight;
    val.frame = CGRectMake(width - 88, 0, 76, 24);
    [row addSubview:val];

    UISlider* sl = [[UISlider alloc] initWithFrame:CGRectMake(10, 24, width - 20, 30)];
    sl.minimumValue = minV;
    sl.maximumValue = maxV;
    sl.value = value;
    sl.minimumTrackTintColor = Accent();
    sl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [sl addAction:[UIAction actionWithHandler:^(UIAction* a) {
        UISlider* s = (UISlider*)a.sender;
        val.text = fmt ? fmt(s.value) : @"";
        if (cb) cb(s.value);
    }] forControlEvents:UIControlEventValueChanged];
    [row addSubview:sl];
    return row;
}

static UIView* PickerRow(CGFloat width, NSString* title, NSString* value, void (^cb)(void)) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 42)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, width - 140, 42);
    [row addSubview:l];

    UIButton* b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.tag = 77;
    b.frame = CGRectMake(width - 128, 7, 116, 28);
    [b setTitle:value forState:UIControlStateNormal];
    [b setTitleColor:TextMain() forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.06];
    b.layer.cornerRadius = 8;
    b.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [b addAction:[UIAction actionWithHandler:^(UIAction* a) { if (cb) cb(); }]
        forControlEvents:UIControlEventTouchUpInside];
    [row addSubview:b];
    return row;
}

static void SetPickerValue(UIView* row, NSString* value) {
    UIButton* b = (UIButton*)[row viewWithTag:77];
    [b setTitle:value forState:UIControlStateNormal];
}

static UIView* TextRow(CGFloat width, UITextField* tf) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 44)];
    tf.frame = CGRectMake(10, 8, width - 20, 30);
    tf.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [row addSubview:tf];
    return row;
}

static UIView* ButtonRow(CGFloat width, NSString* title, void (^cb)(void)) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, 44)];
    UIButton* b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(10, 5, width - 20, 34);
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:TextMain() forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.07];
    b.layer.cornerRadius = 8;
    b.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [b addAction:[UIAction actionWithHandler:^(UIAction* a) { if (cb) cb(); }]
        forControlEvents:UIControlEventTouchUpInside];
    [row addSubview:b];
    return row;
}

static UITextField* MakeField(NSString* placeholder, NSString* value) {
    UITextField* tf = [[UITextField alloc] initWithFrame:CGRectZero];
    tf.text = value;
    tf.placeholder = placeholder;
    tf.textColor = TextMain();
    tf.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    tf.backgroundColor = [UIColor colorWithWhite:1 alpha:0.06];
    tf.layer.cornerRadius = 8;
    tf.returnKeyType = UIReturnKeyDone;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    UILabel* pad = MakeLabel(@"  ", 12, TextDim(), UIFontWeightRegular);
    tf.leftView = pad;
    tf.leftViewMode = UITextFieldViewModeAlways;
    return tf;
}

// ---------------------------------------------------------------- passthrough root
//
// The overlay window is fullscreen and transparent. Without this, UIKit gives
// every touch to the window's root view and the game underneath receives
// nothing. Returning nil for empty areas forwards touches to the game while
// the fab and the panel keep theirs.

@interface CFPassthroughView : UIView
@end

@implementation CFPassthroughView
- (UIView*)hitTest:(CGPoint)point withEvent:(UIEvent*)event {
    UIView* hit = [super hitTest:point withEvent:event];
    return (hit == self) ? nil : hit;
}
@end

// ---------------------------------------------------------------- ESP overlay

@interface CFEspView : UIView
@end

@implementation CFEspView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.userInteractionEnabled = NO;
        self.opaque = NO;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)drawRect:(CGRect)rect {
    const auto& items = EspItems();
    if (items.empty()) return;

    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    const CGFloat scale = self.contentScaleFactor > 0 ? self.contentScaleFactor : 1.0;
    const CGFloat H = self.bounds.size.height;

    float enemyRGBA[4], teamRGBA[4];
    PaletteColor(Cfg().colorEnemy, enemyRGBA);
    PaletteColor(Cfg().colorTeam, teamRGBA);

    UIFont* nameFont = [UIFont systemFontOfSize:9 weight:UIFontWeightSemibold];
    UIFont* distFont = [UIFont monospacedDigitSystemFontOfSize:9 weight:UIFontWeightRegular];

    for (const auto& it : items) {
        const float* col = it.friendly ? teamRGBA : enemyRGBA;
        UIColor* color = [UIColor colorWithRed:col[0] green:col[1] blue:col[2] alpha:0.95];

        CGFloat x = it.x / scale;
        CGFloat w = it.w / scale;
        CGFloat h = it.h / scale;
        CGFloat y = H - (it.y / scale + h);   // Unity screen space is bottom-up

        if (Cfg().espBox && w > 2 && h > 2) {
            CGContextSetStrokeColorWithColor(ctx, color.CGColor);
            CGContextSetLineWidth(ctx, 1.0);
            CGContextStrokeRect(ctx, CGRectMake(x, y, w, h));

            CGFloat c = MIN(6.0, MIN(w, h) * 0.22);
            CGPoint pts[4][3] = {
                {{x, y + c}, {x, y}, {x + c, y}},
                {{x + w - c, y}, {x + w, y}, {x + w, y + c}},
                {{x, y + h - c}, {x, y + h}, {x + c, y + h}},
                {{x + w - c, y + h}, {x + w, y + h}, {x + w, y + h - c}},
            };
            CGContextSetLineWidth(ctx, 2.0);
            for (int i = 0; i < 4; ++i) {
                CGContextMoveToPoint(ctx, pts[i][0].x, pts[i][0].y);
                CGContextAddLineToPoint(ctx, pts[i][1].x, pts[i][1].y);
                CGContextAddLineToPoint(ctx, pts[i][2].x, pts[i][2].y);
                CGContextStrokePath(ctx);
            }
        }

        if (Cfg().espHealth && it.health >= 0.0f && h > 4) {
            CGFloat barW = 3.0;
            CGFloat barX = x - barW - 3.0;
            CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0 alpha:0.45].CGColor);
            CGContextFillRect(ctx, CGRectMake(barX, y, barW, h));
            CGFloat filled = h * MIN(MAX(it.health, 0.0f), 1.0f);
            UIColor* hp = it.health > 0.5f
                ? [UIColor colorWithRed:0.30 green:0.90 blue:0.40 alpha:1]
                : (it.health > 0.25f ? [UIColor colorWithRed:0.98 green:0.78 blue:0.20 alpha:1]
                                     : [UIColor colorWithRed:0.95 green:0.25 blue:0.25 alpha:1]);
            CGContextSetFillColorWithColor(ctx, hp.CGColor);
            CGContextFillRect(ctx, CGRectMake(barX, y + (h - filled), barW, filled));
        }

        if (Cfg().espName && !it.name.empty()) {
            NSString* s = @(it.name.c_str());
            [s drawAtPoint:CGPointMake(x, y - 12)
            withAttributes:@{NSFontAttributeName: nameFont,
                             NSForegroundColorAttributeName: color}];
        }
        if (Cfg().espDistance) {
            NSString* s = [NSString stringWithFormat:@"%.0fm", it.distance];
            [s drawAtPoint:CGPointMake(x, y + h + 1)
            withAttributes:@{NSFontAttributeName: distFont,
                             NSForegroundColorAttributeName: color}];
        }
    }
}

@end

// ---------------------------------------------------------------- floating button

@interface CFFab : UIView <UIGestureRecognizerDelegate>
@property(nonatomic, copy) void (^onTap)(void);
- (void)applyHiddenState:(BOOL)hidden;
- (void)handleTap:(UITapGestureRecognizer*)g;
- (void)handleTriple:(UITapGestureRecognizer*)g;
- (void)handlePan:(UIPanGestureRecognizer*)g;
- (void)handlePinch:(UIPinchGestureRecognizer*)g;
- (void)handlePress:(UILongPressGestureRecognizer*)g;
@end

@implementation CFFab {
    CGSize _startSize;
    UILabel* _glyph;
}

- (instancetype)initWithSize:(CGFloat)size {
    if ((self = [super initWithFrame:CGRectMake(0, 0, size, size)])) {
        self.backgroundColor = [UIColor colorWithWhite:0.06 alpha:0.85];
        self.layer.cornerRadius = size / 2;
        self.layer.borderWidth = 1;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor;

        _glyph = MakeLabel(@"CF", 14, TextMain(), UIFontWeightHeavy);
        _glyph.textAlignment = NSTextAlignmentCenter;
        _glyph.frame = self.bounds;
        _glyph.autoresizingMask = UIViewAutoresizingFlexibleWidth |
                                  UIViewAutoresizingFlexibleHeight;
        [self addSubview:_glyph];

        UITapGestureRecognizer* tap =
            [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];

        UITapGestureRecognizer* triple =
            [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTriple:)];
        triple.numberOfTapsRequired = 3;
        [self addGestureRecognizer:triple];
        [tap requireGestureRecognizerToFail:triple];

        UIPanGestureRecognizer* pan =
            [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        pan.delegate = self;
        [self addGestureRecognizer:pan];

        UIPinchGestureRecognizer* pinch =
            [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(handlePinch:)];
        pinch.delegate = self;
        [self addGestureRecognizer:pinch];

        UILongPressGestureRecognizer* press =
            [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                        action:@selector(handlePress:)];
        press.minimumPressDuration = 0.6;
        [self addGestureRecognizer:press];
    }
    return self;
}

- (void)setDiameter:(CGFloat)size {
    CGRect f = self.frame;
    f.size = CGSizeMake(size, size);
    self.frame = f;
    self.layer.cornerRadius = size / 2;
    _glyph.font = [UIFont systemFontOfSize:MAX(11.0, size * 0.25) weight:UIFontWeightHeavy];
}

- (void)applyHiddenState:(BOOL)hidden {
    CGFloat size = hidden ? 22.0 : (Cfg().fabSize > 24 ? Cfg().fabSize : 56);
    self.alpha = hidden ? 0.28 : 1.0;
    [self setDiameter:size];
    self.backgroundColor = hidden ? [UIColor colorWithWhite:0.10 alpha:0.5]
                                 : [UIColor colorWithWhite:0.06 alpha:0.85];
    _glyph.hidden = hidden;
    Cfg().fabHidden = hidden;
}

- (void)handleTap:(UITapGestureRecognizer*)g {
    if (self.onTap) self.onTap();
}

- (void)handleTriple:(UITapGestureRecognizer*)g {
    [self applyHiddenState:NO];
    SaveConfig();
}

- (void)handlePan:(UIPanGestureRecognizer*)g {
    CGPoint d = [g translationInView:self.superview];
    CGRect f = self.frame;
    f.origin.x += d.x;
    f.origin.y += d.y;
    f.origin.x = MAX(0, MIN(f.origin.x, self.superview.bounds.size.width - f.size.width));
    f.origin.y = MAX(0, MIN(f.origin.y, self.superview.bounds.size.height - f.size.height));
    self.frame = f;
    [g setTranslation:CGPointZero inView:self.superview];

    if (g.state == UIGestureRecognizerStateEnded) {
        Cfg().fabX = f.origin.x;
        Cfg().fabY = f.origin.y;
        SaveUi();
    }
}

- (void)handlePinch:(UIPinchGestureRecognizer*)g {
    if (g.state == UIGestureRecognizerStateBegan) _startSize = self.frame.size;
    CGFloat size = MAX(40.0, MIN(110.0, _startSize.width * g.scale));
    [self setDiameter:size];
    if (g.state == UIGestureRecognizerStateEnded ||
        g.state == UIGestureRecognizerStateCancelled) {
        Cfg().fabSize = (int)lround(size);
        SaveUi();
    }
}

- (void)handlePress:(UILongPressGestureRecognizer*)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    [self applyHiddenState:!Cfg().fabHidden];
    SaveConfig();
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer*)a
    shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer*)b {
    return YES;
}

@end

// ---------------------------------------------------------------- panel

@interface CFPanel : UIView
- (void)selectTab:(NSInteger)index;
- (void)refresh;
- (void)updateStatusWithText:(NSString*)text;
- (void)buildHeader;
- (void)buildTabs;
- (void)buildPages;
- (void)buildAimbotPage:(CGFloat)w;
- (void)buildVisualsPage:(CGFloat)w;
- (void)buildSkinsPage:(CGFloat)w;
- (void)buildConfigsPage:(CGFloat)w;
- (void)reloadConfigList;
- (void)updateSavedLabel;
- (void)cycleConfigList;
- (void)handleDrag:(UIPanGestureRecognizer*)g;
@end

@interface CFPanel ()
@end

@implementation CFPanel {
    NSMutableArray<UIButton*>* _tabs;
    NSMutableArray<UIScrollView*>* _pages;
    NSInteger _activeTab;

    UILabel* _status;
    UITextField* _cfgName;

    UIView* _hitboxRow;
    UIView* _enemyColorRow;
    UIView* _teamColorRow;
    UIView* _skinPresetRow;

    NSMutableArray<NSString*>* _skinPresets;
    NSInteger _skinPresetIndex;

    NSMutableArray<NSString*>* _savedConfigs;
    NSInteger _savedIndex;
    UIView* _savedRow;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithWhite:0.045 alpha:0.97];
        self.layer.cornerRadius = 16;
        self.layer.borderWidth = 1;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.10].CGColor;
        self.layer.masksToBounds = YES;

        _tabs = [NSMutableArray array];
        _pages = [NSMutableArray array];
        _skinPresets = [NSMutableArray arrayWithObjects:
                        @"ak47_asiimov", @"ak47_fireserpent", @"ak47_goldarabesque",
                        @"awp_asiimov", @"awp_atheris", @"deagle_blaze",
                        @"glock_fade", @"glock_neonoir", nil];
        _savedConfigs = [NSMutableArray array];

        [self buildHeader];
        [self buildTabs];
        [self buildPages];
        [self selectTab:0];
    }
    return self;
}

- (void)buildHeader {
    UIView* bar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.bounds.size.width, 44)];
    bar.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self addSubview:bar];

    UILabel* t = MakeLabel(@"CounterFlame", 15, TextMain(), UIFontWeightBold);
    t.frame = CGRectMake(16, 10, 160, 24);
    [bar addSubview:t];

    UILabel* sub = MakeLabel(@"1.4.1 · ios", 10, TextDim(), UIFontWeightRegular);
    sub.frame = CGRectMake(146, 14, 100, 20);
    [bar addSubview:sub];

    UIButton* close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.frame = CGRectMake(self.bounds.size.width - 42, 9, 30, 26);
    close.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [close setTitle:@"✕" forState:UIControlStateNormal];
    [close setTitleColor:TextDim() forState:UIControlStateNormal];
    [close addAction:[UIAction actionWithHandler:^(UIAction* a) {
        self.hidden = YES;
    }] forControlEvents:UIControlEventTouchUpInside];
    [bar addSubview:close];

    UIPanGestureRecognizer* pan =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleDrag:)];
    [bar addGestureRecognizer:pan];
}

- (void)handleDrag:(UIPanGestureRecognizer*)g {
    CGPoint d = [g translationInView:self.superview];
    CGRect f = self.frame;
    f.origin.x += d.x;
    f.origin.y += d.y;
    f.origin.x = MAX(0, MIN(f.origin.x, self.superview.bounds.size.width - f.size.width));
    f.origin.y = MAX(20, MIN(f.origin.y, self.superview.bounds.size.height - 80));
    self.frame = f;
    [g setTranslation:CGPointZero inView:self.superview];
}

- (void)buildTabs {
    NSArray* names = @[@"Aimbot", @"Visuals", @"Skins", @"Configs"];
    CGFloat top = 54;
    for (NSUInteger i = 0; i < names.count; ++i) {
        UIButton* b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(8, top + i * 42, 96, 38);
        b.tag = (NSInteger)i;
        b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        b.contentEdgeInsets = UIEdgeInsetsMake(0, 12, 0, 0);
        [b setTitle:names[i] forState:UIControlStateNormal];
        [b setTitleColor:TextDim() forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        b.layer.cornerRadius = 9;
        [b addAction:[UIAction actionWithHandler:^(UIAction* a) {
            [self selectTab:((UIButton*)a.sender).tag];
        }] forControlEvents:UIControlEventTouchUpInside];
        [_tabs addObject:b];
        [self addSubview:b];
    }

    _status = MakeLabel(@"", 9, TextDim(), UIFontWeightRegular);
    _status.numberOfLines = 2;
    _status.frame = CGRectMake(12, self.bounds.size.height - 36, 96, 30);
    _status.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
    [self addSubview:_status];
}

- (void)buildPages {
    CGFloat x = 112;
    CGFloat w = self.bounds.size.width - x - 8;
    CGFloat h = self.bounds.size.height - 56;
    for (int i = 0; i < 4; ++i) {
        UIScrollView* sv = [[UIScrollView alloc] initWithFrame:CGRectMake(x, 48, w, h)];
        sv.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        sv.showsVerticalScrollIndicator = YES;
        [self addSubview:sv];
        [_pages addObject:sv];
    }
    [self buildAimbotPage:w];
    [self buildVisualsPage:w];
    [self buildSkinsPage:w];
    [self buildConfigsPage:w];
}

- (void)buildAimbotPage:(CGFloat)w {
    UIScrollView* sv = _pages[0];
    Config& c = Cfg();

    UIView* main = Card(@"Main", w);
    CGFloat y = 26;
    AddRowTo(main, ToggleRow(w, @"Enabled", c.aimAssist, ^(BOOL on) {
        Cfg().aimAssist = on;
        SaveConfig();
    }), &y, w);
    AddRowTo(main, SliderRow(w, @"Field of view", 20, 500, c.aimFovPx,
                            ^NSString*(float v) { return [NSString stringWithFormat:@"%.0f", v]; },
                            ^(float v) { Cfg().aimFovPx = v; SaveConfig(); }), &y, w);
    AddRowTo(main, SliderRow(w, @"Smoothing", 0.05, 1.0, c.aimGain,
                            ^NSString*(float v) { return [NSString stringWithFormat:@"%.2f", v]; },
                            ^(float v) { Cfg().aimGain = v; SaveConfig(); }), &y, w);
    AddRowTo(main, SliderRow(w, @"Max deg / tick", 1, 30, c.aimMaxDegPerTick,
                            ^NSString*(float v) { return [NSString stringWithFormat:@"%.1f", v]; },
                            ^(float v) { Cfg().aimMaxDegPerTick = v; SaveConfig(); }), &y, w);
    main.frame = CGRectMake(0, 0, w, y + 6);
    AppendCard(sv, main);

    UIView* sel = Card(@"Selection", w);
    y = 26;
    _hitboxRow = AddRowTo(sel, PickerRow(w, @"Hitbox",
                                        c.aimPart == AimChest ? @"Chest" : @"Head", ^{
        Cfg().aimPart = (Cfg().aimPart == AimHead) ? AimChest : AimHead;
        SaveConfig();
        [self refresh];
    }), &y, w);
    AddRowTo(sel, ToggleRow(w, @"Team check", c.aimIgnoreTeammates, ^(BOOL on) {
        Cfg().aimIgnoreTeammates = on;
        SaveConfig();
    }), &y, w);
    AddRowTo(sel, SliderRow(w, @"Head height (m)", 1.2, 1.95, c.headHeight,
                            ^NSString*(float v) { return [NSString stringWithFormat:@"%.2f", v]; },
                            ^(float v) { Cfg().headHeight = v; SaveConfig(); }), &y, w);
    sel.frame = CGRectMake(0, 0, w, y + 6);
    AppendCard(sv, sel);
}

- (void)buildVisualsPage:(CGFloat)w {
    UIScrollView* sv = _pages[1];
    Config& c = Cfg();

    UIView* wh = Card(@"Wallhack", w);
    CGFloat y = 26;
    AddRowTo(wh, ToggleRow(w, @"Outline through walls", c.wallhack, ^(BOOL on) {
        Features::SetWallhack(on);
        SaveConfig();
    }), &y, w);
    AddRowTo(wh, ToggleRow(w, @"Remove occlusion culling", c.noCulling, ^(BOOL on) {
        Features::SetNoCulling(on);
        SaveConfig();
    }), &y, w);
    wh.frame = CGRectMake(0, 0, w, y + 6);
    AppendCard(sv, wh);

    UIView* esp = Card(@"ESP", w);
    y = 26;
    AddRowTo(esp, ToggleRow(w, @"Box", c.espBox, ^(BOOL on) {
        Cfg().espBox = on; SaveConfig();
    }), &y, w);
    AddRowTo(esp, ToggleRow(w, @"Health bar", c.espHealth, ^(BOOL on) {
        Cfg().espHealth = on; SaveConfig();
    }), &y, w);
    AddRowTo(esp, ToggleRow(w, @"Name", c.espName, ^(BOOL on) {
        Cfg().espName = on; SaveConfig();
    }), &y, w);
    AddRowTo(esp, ToggleRow(w, @"Distance", c.espDistance, ^(BOOL on) {
        Cfg().espDistance = on; SaveConfig();
    }), &y, w);
    AddRowTo(esp, ToggleRow(w, @"Team check", c.espTeamCheck, ^(BOOL on) {
        Cfg().espTeamCheck = on; SaveConfig();
    }), &y, w);
    AddRowTo(esp, SliderRow(w, @"Max distance", 50, 500, c.espMaxDistance,
                            ^NSString*(float v) { return [NSString stringWithFormat:@"%.0fm", v]; },
                            ^(float v) { Cfg().espMaxDistance = v; SaveConfig(); }), &y, w);
    esp.frame = CGRectMake(0, 0, w, y + 6);
    AppendCard(sv, esp);

    UIView* colors = Card(@"Colors", w);
    y = 26;
    _enemyColorRow = AddRowTo(colors, PickerRow(w, @"Enemy", @(PaletteName(c.colorEnemy)), ^{
        Cfg().colorEnemy = (Cfg().colorEnemy + 1) % kPaletteCount;
        SaveConfig();
        [self refresh];
    }), &y, w);
    _teamColorRow = AddRowTo(colors, PickerRow(w, @"Team", @(PaletteName(c.colorTeam)), ^{
        Cfg().colorTeam = (Cfg().colorTeam + 1) % kPaletteCount;
        SaveConfig();
        [self refresh];
    }), &y, w);
    colors.frame = CGRectMake(0, 0, w, y + 6);
    AppendCard(sv, colors);
}

- (void)buildSkinsPage:(CGFloat)w {
    UIScrollView* sv = _pages[2];
    Config& c = Cfg();

    UIView* sk = Card(@"Skin changer", w);
    CGFloat y = 26;
    AddRowTo(sk, ToggleRow(w, @"Enabled", c.skinChanger, ^(BOOL on) {
        Features::SetSkinChanger(on);
        SaveConfig();
    }), &y, w);

    UITextField* idField = MakeField(@"skin id", @(c.skinId));
    [idField addAction:[UIAction actionWithHandler:^(UIAction* a) {
        UITextField* t = (UITextField*)a.sender;
        SetSkinId(t.text.UTF8String);
        SaveConfig();
        [t resignFirstResponder];
    }] forControlEvents:UIControlEventEditingDidEndOnExit];
    AddRowTo(sk, TextRow(w, idField), &y, w);

    _skinPresetRow = AddRowTo(sk, PickerRow(w, @"Presets", _skinPresets[_skinPresetIndex], ^{
        _skinPresetIndex = (_skinPresetIndex + 1) % (NSInteger)_skinPresets.count;
        SetSkinId(_skinPresets[_skinPresetIndex].UTF8String);
        SaveConfig();
        [self refresh];
    }), &y, w);

    AddRowTo(sk, ButtonRow(w, @"Apply skin id", ^{
        SetSkinId(_skinPresets[_skinPresetIndex].UTF8String);
        SaveConfig();
    }), &y, w);
    sk.frame = CGRectMake(0, 0, w, y + 6);
    AppendCard(sv, sk);
}

- (void)buildConfigsPage:(CGFloat)w {
    UIScrollView* sv = _pages[3];

    UIView* cf = Card(@"Configs", w);
    CGFloat y = 26;

    _cfgName = MakeField(@"config name", @"");
    AddRowTo(cf, TextRow(w, _cfgName), &y, w);

    AddRowTo(cf, ButtonRow(w, @"Save as preset", ^{
        NSString* name = _cfgName.text.length ? _cfgName.text : @"default";
        SaveNamedConfig(name.UTF8String);
        [self reloadConfigList];
        [_cfgName resignFirstResponder];
    }), &y, w);

    _savedRow = PickerRow(w, @"Preset", @"(none)", ^{
        [self cycleConfigList];
    });
    AddRowTo(cf, _savedRow, &y, w);

    AddRowTo(cf, ButtonRow(w, @"Load preset", ^{
        if (_savedConfigs.count == 0) return;
        NSInteger idx = _savedIndex;
        if (idx < 0 || idx >= (NSInteger)_savedConfigs.count) idx = 0;
        LoadNamedConfig(_savedConfigs[idx].UTF8String);
        [self refresh];
    }), &y, w);

    AddRowTo(cf, ButtonRow(w, @"Delete preset", ^{
        if (_savedConfigs.count == 0) return;
        NSInteger idx = _savedIndex;
        if (idx < 0 || idx >= (NSInteger)_savedConfigs.count) idx = 0;
        DeleteNamedConfig(_savedConfigs[idx].UTF8String);
        [self reloadConfigList];
    }), &y, w);

    AddRowTo(cf, ButtonRow(w, @"Reset to defaults", ^{
        ResetDefaults();
        [self refresh];
    }), &y, w);

    AddRowTo(cf, ToggleRow(w, @"Hide circle (3 taps to restore)", Cfg().fabHidden, ^(BOOL on) {
        [[NSNotificationCenter defaultCenter] postNotificationName:@"CF_FAB_HIDDEN"
                                                            object:@(on)];
        SaveConfig();
    }), &y, w);

    cf.frame = CGRectMake(0, 0, w, y + 6);
    AppendCard(sv, cf);
    [self reloadConfigList];
}

- (void)reloadConfigList {
    [_savedConfigs removeAllObjects];
    for (const auto& n : ListNamedConfigs())
        [_savedConfigs addObject:[NSString stringWithUTF8String:n.c_str()]];
    _savedIndex = 0;
    [self updateSavedLabel];
}

- (void)updateSavedLabel {
    NSString* text = _savedConfigs.count ? _savedConfigs[_savedIndex] : @"(none)";
    if (_savedRow) SetPickerValue(_savedRow, text);
}

- (void)cycleConfigList {
    if (_savedConfigs.count == 0) [self reloadConfigList];
    if (_savedConfigs.count == 0) return;
    _savedIndex = (_savedIndex + 1) % (NSInteger)_savedConfigs.count;
    [self updateSavedLabel];
}

- (void)selectTab:(NSInteger)index {
    _activeTab = index;
    for (NSUInteger i = 0; i < _pages.count; ++i)
        _pages[i].hidden = ((NSInteger)i != index);
    for (UIButton* b in _tabs) {
        BOOL on = (b.tag == index);
        b.backgroundColor = on ? [UIColor colorWithWhite:1 alpha:0.07] : UIColor.clearColor;
        [b setTitleColor:on ? TextMain() : TextDim() forState:UIControlStateNormal];
    }
}

- (void)refresh {
    Config& c = Cfg();
    if (_hitboxRow) SetPickerValue(_hitboxRow, c.aimPart == AimChest ? @"Chest" : @"Head");
    if (_enemyColorRow) SetPickerValue(_enemyColorRow, @(PaletteName(c.colorEnemy)));
    if (_teamColorRow) SetPickerValue(_teamColorRow, @(PaletteName(c.colorTeam)));
    if (_skinPresetRow) SetPickerValue(_skinPresetRow, _skinPresets[_skinPresetIndex]);
    [self updateSavedLabel];
}

- (void)updateStatusWithText:(NSString*)text {
    _status.text = text;
}

@end

// ---------------------------------------------------------------- driver

@interface CFDriver : NSObject
@property(nonatomic, strong) CADisplayLink* link;
@property(nonatomic, strong) CFEspView* esp;
@end

static CFDriver* gDriver = nil;
static UIWindow* gWindow = nil;
static CFPanel*  gPanel = nil;
static CFFab*    gFab = nil;

@implementation CFDriver
- (void)tick:(CADisplayLink*)link {
    @autoreleasepool {
        Features::Tick();
        [self.esp setNeedsDisplay];

        static int frame = 0;
        if ((frame++ % 20) == 0) {
            if (!gWindow) PresentMenu();
            RefreshStatusLine();
        }
    }
}
@end

namespace cf {

void PresentMenu() {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gWindow) return;
        UIWindowScene* scene = nil;
        for (UIScene* s in UIApplication.sharedApplication.connectedScenes) {
            if ([s isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene*)s; break; }
        }
        if (!scene) { Log("[menu] no window scene yet"); return; }

        gWindow = [[UIWindow alloc] initWithWindowScene:scene];
        gWindow.frame = UIScreen.mainScreen.bounds;
        gWindow.windowLevel = UIWindowLevelAlert + 1;
        gWindow.backgroundColor = UIColor.clearColor;
        UIViewController* vc = [[UIViewController alloc] init];
        CFPassthroughView* rootView = [[CFPassthroughView alloc] initWithFrame:gWindow.bounds];
        rootView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        rootView.backgroundColor = UIColor.clearColor;
        vc.view = rootView;
        gWindow.rootViewController = vc;

        UIView* root = rootView;

        CFEspView* esp = [[CFEspView alloc] initWithFrame:root.bounds];
        esp.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [root addSubview:esp];

        CGFloat w = MIN(root.bounds.size.width - 24, 430);
        CGFloat h = MIN(root.bounds.size.height - 140, 600);
        gPanel = [[CFPanel alloc] initWithFrame:CGRectMake((root.bounds.size.width - w) / 2,
                                                          76, w, h)];
        gPanel.hidden = YES;
        [root addSubview:gPanel];

        CGFloat fabSize = Cfg().fabSize > 24 ? Cfg().fabSize : 56;
        gFab = [[CFFab alloc] initWithSize:fabSize];
        CGFloat fx = Cfg().fabX >= 0 ? Cfg().fabX : root.bounds.size.width - fabSize - 14;
        CGFloat fy = Cfg().fabY >= 0 ? Cfg().fabY : 96;
        gFab.frame = CGRectMake(fx, fy, fabSize, fabSize);
        gFab.onTap = ^{ gPanel.hidden = !gPanel.hidden; };
        [root addSubview:gFab];
        [gFab applyHiddenState:Cfg().fabHidden];

        [[NSNotificationCenter defaultCenter] addObserverForName:@"CF_FAB_HIDDEN"
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification* n) {
            [gFab applyHiddenState:[n.object boolValue]];
        }];

        gWindow.hidden = NO;
        if (gDriver) gDriver.esp = esp;
        Log("[menu] presented");
    });
}

void StartFrameDriver() {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gDriver) return;
        gDriver = [[CFDriver alloc] init];
        gDriver.link = [CADisplayLink displayLinkWithTarget:gDriver selector:@selector(tick:)];
        gDriver.link.preferredFramesPerSecond = 0;
        [gDriver.link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
        Log("[driver] display link started");
    });
}

void RefreshStatusLine() {
    if (!gPanel) return;
    Snapshot& s = Snap();
    Registry& r = Reg();
    NSString* text = [NSString stringWithFormat:@"pc %zu hull %zu ent %zu\n%@%@",
                      r.controllers.Size(), r.hulls.Size(), s.entities.size(),
                      s.localController ? @"local ok " : @"local - ",
                      s.localAiming ? @"aim ok" : @"aim -"];
    [gPanel updateStatusWithText:text];
}

} // namespace cf
