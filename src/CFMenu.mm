// CFMenu.mm - floating button + declarative tabbed panel + ESP overlay.
//
// Every control is bound directly to a Config member pointer, so adding a
// setting to CFConfig.hpp automatically gives it storage and persistence.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

#include "CFMenu.hpp"
#include "CFConfig.hpp"
#include "CFRegistry.hpp"
#include "CFFeatures.hpp"
#include "CFRuntime.hpp"

#include <cmath>
#include <cstdarg>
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
    CGFloat h = 28;
    for (UIView* s in v.subviews) h = MAX(h, CGRectGetMaxY(s.frame) + 4);
    v.frame = CGRectMake(0, 0, width, h);
    return v;
}

static void AppendRow(UIView* card, UIView* row, CGFloat* y, CGFloat width) {
    row.frame = CGRectMake(0, *y, width, row.frame.size.height);
    [card addSubview:row];
    *y += row.frame.size.height;
    CGRect f = card.frame;
    f.size.height = *y + 4;
    card.frame = f;
}

static void AppendCard(UIScrollView* sv, UIView* card) {
    CGFloat off = 10;
    for (UIView* v in sv.subviews) off = MAX(off, CGRectGetMaxY(v.frame) + 10);
    card.frame = CGRectOffset(card.frame, 0, off);
    [sv addSubview:card];
    sv.contentSize = CGSizeMake(sv.bounds.size.width, CGRectGetMaxY(card.frame) + 16);
}

// ---------------------------------------------------------------- bound rows

static UIView* ToggleRow(CGFloat w, NSString* title, bool Config::*m, void (^after)(bool) = nil) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 42)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, w - 80, 42);
    [row addSubview:l];
    UISwitch* sw = [[UISwitch alloc] initWithFrame:CGRectMake(w - 62, 6, 51, 31)];
    sw.onTintColor = Accent();
    sw.on = (Cfg().*m);
    sw.transform = CGAffineTransformMakeScale(0.78, 0.78);
    [sw addAction:[UIAction actionWithHandler:^(UIAction* a) {
        BOOL v = ((UISwitch*)a.sender).isOn;
        Cfg().*m = v;
        SaveConfig();
        if (after) after(v);
    }] forControlEvents:UIControlEventValueChanged];
    [row addSubview:sw];
    return row;
}

static UIView* SliderRow(CGFloat w, NSString* title, float Config::*m, float lo, float hi) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 56)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, w - 100, 24);
    [row addSubview:l];
    UILabel* val = MakeLabel([NSString stringWithFormat:@"%.2f", Cfg().*m], 11,
                             TextDim(), UIFontWeightMedium);
    val.textAlignment = NSTextAlignmentRight;
    val.frame = CGRectMake(w - 88, 0, 76, 24);
    [row addSubview:val];
    UISlider* sl = [[UISlider alloc] initWithFrame:CGRectMake(10, 24, w - 20, 30)];
    sl.minimumValue = lo; sl.maximumValue = hi; sl.value = (Cfg().*m);
    sl.minimumTrackTintColor = Accent();
    [sl addAction:[UIAction actionWithHandler:^(UIAction* a) {
        UISlider* s = (UISlider*)a.sender;
        val.text = [NSString stringWithFormat:@"%.2f", s.value];
        Cfg().*m = s.value;
        SaveConfig();
    }] forControlEvents:UIControlEventValueChanged];
    [row addSubview:sl];
    return row;
}

static UIView* IntSliderRow(CGFloat w, NSString* title, int Config::*m, int lo, int hi) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 56)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, w - 100, 24);
    [row addSubview:l];
    UILabel* val = MakeLabel([NSString stringWithFormat:@"%d", Cfg().*m], 11,
                             TextDim(), UIFontWeightMedium);
    val.textAlignment = NSTextAlignmentRight;
    val.frame = CGRectMake(w - 88, 0, 76, 24);
    [row addSubview:val];
    UISlider* sl = [[UISlider alloc] initWithFrame:CGRectMake(10, 24, w - 20, 30)];
    sl.minimumValue = (float)lo; sl.maximumValue = (float)hi; sl.value = (float)(Cfg().*m);
    sl.minimumTrackTintColor = Accent();
    [sl addAction:[UIAction actionWithHandler:^(UIAction* a) {
        int v = (int)lroundf(((UISlider*)a.sender).value);
        val.text = [NSString stringWithFormat:@"%d", v];
        Cfg().*m = v;
        SaveConfig();
    }] forControlEvents:UIControlEventValueChanged];
    [row addSubview:sl];
    return row;
}

static UIView* PickerRow(CGFloat w, NSString* title, int Config::*m, NSArray<NSString*>* opts) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 42)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, w - 150, 42);
    [row addSubview:l];
    UIButton* b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.tag = 77;
    b.frame = CGRectMake(w - 138, 7, 126, 28);
    NSInteger idx = MIN(MAX(0, Cfg().*m), (NSInteger)opts.count - 1);
    [b setTitle:opts[idx] forState:UIControlStateNormal];
    [b setTitleColor:TextMain() forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.06];
    b.layer.cornerRadius = 8;
    [b addAction:[UIAction actionWithHandler:^(UIAction* a) {
        Cfg().*m = (Cfg().*m + 1) % (int)opts.count;
        [(UIButton*)a.sender setTitle:opts[Cfg().*m] forState:UIControlStateNormal];
        SaveConfig();
    }] forControlEvents:UIControlEventTouchUpInside];
    [row addSubview:b];
    return row;
}

static UIView* ColorRow(CGFloat w, NSString* title, int Config::*m) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 42)];
    UILabel* l = MakeLabel(title, 13, TextMain(), UIFontWeightRegular);
    l.frame = CGRectMake(12, 0, w - 150, 42);
    [row addSubview:l];
    UIButton* b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.tag = 77;
    b.frame = CGRectMake(w - 138, 10, 126, 22);
    b.layer.cornerRadius = 6;
    b.layer.borderWidth = 1;
    b.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.2].CGColor;
    b.titleLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightMedium];
    float rgba[4];
    PaletteColor(Cfg().*m, rgba);
    b.backgroundColor = [UIColor colorWithRed:rgba[0] green:rgba[1] blue:rgba[2] alpha:0.55];
    [b setTitle:@(PaletteName(Cfg().*m)) forState:UIControlStateNormal];
    [b setTitleColor:TextMain() forState:UIControlStateNormal];
    [b addAction:[UIAction actionWithHandler:^(UIAction* a) {
        Cfg().*m = (Cfg().*m + 1) % kPaletteCount;
        float c[4]; PaletteColor(Cfg().*m, c);
        UIButton* bb = (UIButton*)a.sender;
        bb.backgroundColor = [UIColor colorWithRed:c[0] green:c[1] blue:c[2] alpha:0.55];
        [bb setTitle:@(PaletteName(Cfg().*m)) forState:UIControlStateNormal];
        SaveConfig();
    }] forControlEvents:UIControlEventTouchUpInside];
    [row addSubview:b];
    return row;
}

static UIView* FieldRow(CGFloat w, NSString* label, NSString* placeholder,
                        char* buf, size_t cap, UITextField* __strong* out) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 68)];
    UILabel* l = MakeLabel(label, 11, TextDim(), UIFontWeightMedium);
    l.frame = CGRectMake(12, 0, w - 24, 18);
    [row addSubview:l];
    UITextField* tf = [[UITextField alloc] initWithFrame:CGRectMake(10, 20, w - 20, 34)];
    tf.text = @(buf); tf.placeholder = placeholder;
    tf.textColor = TextMain();
    tf.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular];
    tf.backgroundColor = [UIColor colorWithWhite:1 alpha:0.06];
    tf.layer.cornerRadius = 8;
    tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
    tf.autocorrectionType = UITextAutocorrectionTypeNo;
    tf.returnKeyType = UIReturnKeyDone;
    [tf addAction:[UIAction actionWithHandler:^(UIAction* a) {
        UITextField* f = (UITextField*)a.sender;
        strncpy(buf, f.text.UTF8String ?: "", cap - 1);
        buf[cap - 1] = 0;
        SaveConfig();
    }] forControlEvents:UIControlEventEditingDidEnd];
    [row addSubview:tf];
    if (out) *out = tf;
    return row;
}

static UIView* ButtonRow(CGFloat w, NSString* title, void (^cb)(void)) {
    UIView* row = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 44)];
    UIButton* b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(10, 5, w - 20, 34);
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:TextMain() forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.07];
    b.layer.cornerRadius = 8;
    [b addAction:[UIAction actionWithHandler:^(UIAction* a) { if (cb) cb(); }]
        forControlEvents:UIControlEventTouchUpInside];
    [row addSubview:b];
    return row;
}

// short adders
static void AddT(UIView* c, CGFloat* y, CGFloat w, NSString* s, bool Config::*m,
                 void (^after)(bool) = nil) { AppendRow(c, ToggleRow(w, s, m, after), y, w); }
static void AddS(UIView* c, CGFloat* y, CGFloat w, NSString* s, float Config::*m,
                 float lo, float hi) { AppendRow(c, SliderRow(w, s, m, lo, hi), y, w); }
static void AddSI(UIView* c, CGFloat* y, CGFloat w, NSString* s, int Config::*m,
                  int lo, int hi) { AppendRow(c, IntSliderRow(w, s, m, lo, hi), y, w); }
static void AddP(UIView* c, CGFloat* y, CGFloat w, NSString* s, int Config::*m,
                 NSArray<NSString*>* o) { AppendRow(c, PickerRow(w, s, m, o), y, w); }
static void AddC(UIView* c, CGFloat* y, CGFloat w, NSString* s, int Config::*m) {
    AppendRow(c, ColorRow(w, s, m), y, w);
}
static void AddF(UIView* c, CGFloat* y, CGFloat w, NSString* label, NSString* ph,
                 char* buf, size_t cap, UITextField* __strong* out = nullptr) {
    AppendRow(c, FieldRow(w, label, ph, buf, cap, out), y, w);
}
static void AddB(UIView* c, CGFloat* y, CGFloat w, NSString* s, void (^cb)(void)) {
    AppendRow(c, ButtonRow(w, s, cb), y, w);
}

static NSArray<NSString*>* OffOn()   { return @[@"Off", @"On"]; }
static NSArray<NSString*>* Opts(int n, ...) {
    NSMutableArray* a = [NSMutableArray array];
    va_list ap; va_start(ap, n);
    for (int i = 0; i < n; ++i) [a addObject:va_arg(ap, NSString*)];
    va_end(ap);
    return a;
}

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
    float enemy[4], team[4];
    PaletteColor(Cfg().colorEnemy, enemy); PaletteColor(Cfg().colorTeam, team);
    UIFont* nf = [UIFont systemFontOfSize:9 weight:UIFontWeightSemibold];
    UIFont* df = [UIFont monospacedDigitSystemFontOfSize:9 weight:UIFontWeightRegular];
    for (const auto& it : items) {
        const float* col = it.friendly ? team : enemy;
        UIColor* color = [UIColor colorWithRed:col[0] green:col[1] blue:col[2] alpha:0.95];
        CGFloat x = it.x / scale, w = it.w / scale, h = it.h / scale;
        CGFloat y = H - (it.y / scale + h);
        if (Cfg().espBox && w > 2 && h > 2) {
            CGContextSetStrokeColorWithColor(ctx, color.CGColor);
            CGContextSetLineWidth(ctx, 1.0);
            CGContextStrokeRect(ctx, CGRectMake(x, y, w, h));
            CGFloat c = MIN(6.0, MIN(w, h) * 0.22);
            CGPoint p[4][3] = {
                {{x,y+c},{x,y},{x+c,y}},
                {{x+w-c,y},{x+w,y},{x+w,y+c}},
                {{x,y+h-c},{x,y+h},{x+c,y+h}},
                {{x+w-c,y+h},{x+w,y+h},{x+w,y+h-c}},
            };
            CGContextSetLineWidth(ctx, 2.0);
            for (int i = 0; i < 4; ++i) {
                CGContextMoveToPoint(ctx, p[i][0].x, p[i][0].y);
                CGContextAddLineToPoint(ctx, p[i][1].x, p[i][1].y);
                CGContextAddLineToPoint(ctx, p[i][2].x, p[i][2].y);
                CGContextStrokePath(ctx);
            }
        }
        if (Cfg().espHealth && it.health >= 0 && h > 4) {
            CGFloat bw = 3, bx = x - bw - 3;
            CGContextSetFillColorWithColor(ctx, [UIColor colorWithWhite:0 alpha:0.45].CGColor);
            CGContextFillRect(ctx, CGRectMake(bx, y, bw, h));
            CGFloat f = h * MIN(MAX(it.health, 0.0f), 1.0f);
            UIColor* hp = it.health > 0.5f ? [UIColor colorWithRed:0.30 green:0.90 blue:0.40 alpha:1]
                        : (it.health > 0.25f ? [UIColor colorWithRed:0.98 green:0.78 blue:0.20 alpha:1]
                                             : [UIColor colorWithRed:0.95 green:0.25 blue:0.25 alpha:1]);
            CGContextSetFillColorWithColor(ctx, hp.CGColor);
            CGContextFillRect(ctx, CGRectMake(bx, y + (h - f), bw, f));
        }
        if (Cfg().espName && !it.name.empty()) {
            [@(it.name.c_str()) drawAtPoint:CGPointMake(x, y - 12)
              withAttributes:@{NSFontAttributeName:nf, NSForegroundColorAttributeName:color}];
        }
        if (Cfg().espDistance) {
            [[NSString stringWithFormat:@"%.0fm", it.distance] drawAtPoint:CGPointMake(x, y + h + 1)
              withAttributes:@{NSFontAttributeName:df, NSForegroundColorAttributeName:color}];
        }
    }
}
@end

// ---------------------------------------------------------------- passthrough

@interface CFPassthroughView : UIView
@end
@implementation CFPassthroughView
- (UIView*)hitTest:(CGPoint)point withEvent:(UIEvent*)event {
    UIView* hit = [super hitTest:point withEvent:event];
    return (hit == self) ? nil : hit;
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

@implementation CFFab { CGSize _startSize; UILabel* _glyph; }
- (instancetype)initWithSize:(CGFloat)size {
    if ((self = [super initWithFrame:CGRectMake(0, 0, size, size)])) {
        self.backgroundColor = [UIColor colorWithWhite:0.06 alpha:0.85];
        self.layer.cornerRadius = size / 2;
        self.layer.borderWidth = 1;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor;
        _glyph = MakeLabel(@"CF", 14, TextMain(), UIFontWeightHeavy);
        _glyph.textAlignment = NSTextAlignmentCenter;
        _glyph.frame = self.bounds;
        _glyph.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self addSubview:_glyph];
        UITapGestureRecognizer* tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];
        UITapGestureRecognizer* tri = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTriple:)];
        tri.numberOfTapsRequired = 3;
        [self addGestureRecognizer:tri];
        [tap requireGestureRecognizerToFail:tri];
        UIPanGestureRecognizer* pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        pan.delegate = self;
        [self addGestureRecognizer:pan];
        UIPinchGestureRecognizer* pinch = [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(handlePinch:)];
        pinch.delegate = self;
        [self addGestureRecognizer:pinch];
        UILongPressGestureRecognizer* press = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handlePress:)];
        press.minimumPressDuration = 0.6;
        [self addGestureRecognizer:press];
    }
    return self;
}
- (void)setDiameter:(CGFloat)size {
    CGRect f = self.frame; f.size = CGSizeMake(size, size); self.frame = f;
    self.layer.cornerRadius = size / 2;
    _glyph.font = [UIFont systemFontOfSize:MAX(11.0, size * 0.25) weight:UIFontWeightHeavy];
}
- (void)applyHiddenState:(BOOL)hidden {
    CGFloat size = hidden ? 22 : (Cfg().fabSize > 24 ? Cfg().fabSize : 56);
    self.alpha = hidden ? 0.28 : 1.0;
    [self setDiameter:size];
    self.backgroundColor = hidden ? [UIColor colorWithWhite:0.10 alpha:0.5]
                                  : [UIColor colorWithWhite:0.06 alpha:0.85];
    _glyph.hidden = hidden;
    Cfg().fabHidden = hidden;
}
- (void)handleTap:(UITapGestureRecognizer*)g { if (self.onTap) self.onTap(); }
- (void)handleTriple:(UITapGestureRecognizer*)g { [self applyHiddenState:NO]; SaveConfig(); }
- (void)handlePan:(UIPanGestureRecognizer*)g {
    CGPoint d = [g translationInView:self.superview];
    CGRect f = self.frame;
    f.origin.x += d.x; f.origin.y += d.y;
    f.origin.x = MAX(0, MIN(f.origin.x, self.superview.bounds.size.width - f.size.width));
    f.origin.y = MAX(0, MIN(f.origin.y, self.superview.bounds.size.height - f.size.height));
    self.frame = f;
    [g setTranslation:CGPointZero inView:self.superview];
    if (g.state == UIGestureRecognizerStateEnded) {
        Cfg().fabX = f.origin.x; Cfg().fabY = f.origin.y; SaveUi();
    }
}
- (void)handlePinch:(UIPinchGestureRecognizer*)g {
    if (g.state == UIGestureRecognizerStateBegan) _startSize = self.frame.size;
    CGFloat size = MAX(40.0, MIN(110.0, _startSize.width * g.scale));
    [self setDiameter:size];
    if (g.state == UIGestureRecognizerStateEnded || g.state == UIGestureRecognizerStateCancelled) {
        Cfg().fabSize = (int)lround(size); SaveUi();
    }
}
- (void)handlePress:(UILongPressGestureRecognizer*)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    [self applyHiddenState:!Cfg().fabHidden]; SaveConfig();
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer*)a
    shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer*)b { return YES; }
@end

// ---------------------------------------------------------------- panel

@interface CFPanel : UIView
- (void)selectTab:(NSInteger)index;
- (void)refresh;
- (void)updateStatusWithText:(NSString*)text;
@end

@implementation CFPanel {
    NSMutableArray<UIButton*>* _tabs;
    NSMutableArray<UIScrollView*>* _pages;
    NSInteger _active;
    UILabel* _status;
    UITextField* _cfgName;
    UILabel* _cfgList;
    NSInteger _cfgIndex;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithWhite:0.05 alpha:0.94];
        self.layer.cornerRadius = 12;
        self.layer.borderWidth = 1;
        self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.14].CGColor;
        _active = 0;
        _cfgIndex = 0;
        [self buildHeader];
        [self buildTabs];
        [self buildPages];
    }
    return self;
}

- (void)buildHeader {
    UILabel* t = MakeLabel(@"COUNTERFLAME", 11, TextMain(), UIFontWeightHeavy);
    t.frame = CGRectMake(12, 8, 180, 20);
    [self addSubview:t];
    _status = MakeLabel(@"", 9, TextDim(), UIFontWeightRegular);
    _status.frame = CGRectMake(12, 26, self.bounds.size.width - 24, 22);
    _status.numberOfLines = 2;
    [self addSubview:_status];
    UIButton* x = [UIButton buttonWithType:UIButtonTypeSystem];
    [x setTitle:@"✕" forState:UIControlStateNormal];
    [x setTitleColor:TextDim() forState:UIControlStateNormal];
    x.frame = CGRectMake(self.bounds.size.width - 42, 6, 34, 30);
    [x addAction:[UIAction actionWithHandler:^(UIAction* a) { self.hidden = YES; }]
        forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:x];
}

- (void)buildTabs {
    NSArray* names = @[@"Rage", @"Legit", @"Vis", @"Misc", @"Amb", @"Inv", @"Cfg"];
    UIScrollView* rail = [[UIScrollView alloc] initWithFrame:CGRectMake(6, 50, self.bounds.size.width - 12, 32)];
    rail.showsHorizontalScrollIndicator = NO;
    _tabs = [NSMutableArray array];
    CGFloat x = 0;
    for (NSString* n in names) {
        UIButton* b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(x, 0, 62, 30);
        [b setTitle:n forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        [b setTitleColor:TextMain() forState:UIControlStateNormal];
        b.backgroundColor = [UIColor colorWithWhite:1 alpha:0.05];
        b.layer.cornerRadius = 7;
        NSInteger idx = [_tabs count];
        [b addAction:[UIAction actionWithHandler:^(UIAction* a) { [self selectTab:idx]; }]
            forControlEvents:UIControlEventTouchUpInside];
        [rail addSubview:b];
        [_tabs addObject:b];
        x += 66;
    }
    rail.contentSize = CGSizeMake(x, 32);
    [self addSubview:rail];
}

- (UIScrollView*)newPage {
    UIScrollView* sv = [[UIScrollView alloc] initWithFrame:
        CGRectMake(6, 88, self.bounds.size.width - 12, self.bounds.size.height - 96)];
    sv.showsVerticalScrollIndicator = YES;
    sv.hidden = YES;
    [self addSubview:sv];
    return sv;
}

- (void)buildPages {
    _pages = [NSMutableArray array];
    for (int i = 0; i < 7; ++i) [_pages addObject:[self newPage]];
    [self buildRagePage:_pages[0]];
    [self buildLegitPage:_pages[1]];
    [self buildVisPage:_pages[2]];
    [self buildMiscPage:_pages[3]];
    [self buildAmbPage:_pages[4]];
    [self buildInvPage:_pages[5]];
    [self buildCfgPage:_pages[6]];
    [self selectTab:0];
}

- (void)buildRagePage:(UIScrollView*)sv {
    CGFloat w = sv.bounds.size.width, y = 28;
    UIView* c = Card(@"MAIN", w);
    AddT(c, &y, w, @"Enabled", &Config::rageEnabled);
    AddT(c, &y, w, @"Silent Aim", &Config::rageSilentAim);
    AddT(c, &y, w, @"Automatic Fire", &Config::rageAutoFire);
    AddS(c, &y, w, @"Aim FOV", &Config::aimFovPx, 0, 500);
    AddS(c, &y, w, @"Aim Speed", &Config::rageAimSpeed, 0, 20);
    AddS(c, &y, w, @"Reaction Time", &Config::rageReactionTime, 0, 500);
    AddS(c, &y, w, @"Kill Delay", &Config::rageKillDelay, 0, 500);
    AddS(c, &y, w, @"Max Walls", &Config::rageMaxWalls, 0, 10);
    AddS(c, &y, w, @"Backtrack", &Config::backtrackTime, 0, 500);
    AddT(c, &y, w, @"Selftrack", &Config::rageSelftrack);
    AddT(c, &y, w, @"Spoof FPS", &Config::rageSpoofFps);
    AddT(c, &y, w, @"Refine Shot", &Config::rageRefineShot);
    AddT(c, &y, w, @"Field of View", &Config::rageFovOn);
    AddT(c, &y, w, @"Rapid Fire", &Config::rageRapidFire);
    AppendCard(sv, c);

    y = 28; c = Card(@"SELECTION", w);
    AddP(c, &y, w, @"Weapon Profile", &Config::rageWeaponProfile,
         Opts(7, @"Global", @"Pistols", @"SMGs", @"Rifles", @"Shotguns", @"Snipers", @"LMGs"));
    AddT(c, &y, w, @"Head", &Config::rageHitHead);
    AddT(c, &y, w, @"Chest", &Config::rageHitChest);
    AddT(c, &y, w, @"Stomach", &Config::rageHitStomach);
    AddT(c, &y, w, @"Arms", &Config::rageHitArms);
    AddT(c, &y, w, @"Legs", &Config::rageHitLegs);
    AddT(c, &y, w, @"Feet", &Config::rageHitFeet);
    AddT(c, &y, w, @"Extrapolation", &Config::rageExtrapolation);
    AddT(c, &y, w, @"Hit Chance", &Config::rageHitChance);
    AddT(c, &y, w, @"Double Tap (HC)", &Config::rageDoubleTapHC);
    AddT(c, &y, w, @"Strict", &Config::rageStrict);
    AddS(c, &y, w, @"Min Damage", &Config::rageMinDamage, 0, 200);
    AddP(c, &y, w, @"Quick Stop", &Config::rageQuickStopMode,
         Opts(4, @"Early", @"Between Shots", @"Force Accuracy", @"In Air"));
    AddT(c, &y, w, @"Quick Scope", &Config::rageQuickScope);
    AppendCard(sv, c);

    y = 28; c = Card(@"OTHER", w);
    AddP(c, &y, w, @"History", &Config::rageHistory, Opts(3, @"Disabled", @"Minimum", @"Maximum"));
    AddT(c, &y, w, @"Delay Shot: On Peek", &Config::rageDelayOnPeek);
    AddT(c, &y, w, @"Delay Shot: Unlag", &Config::rageDelayUnlag);
    AddT(c, &y, w, @"Delay Shot: Lethal", &Config::rageDelayLethal);
    AddP(c, &y, w, @"Remove Spread", &Config::rageRemoveSpread, Opts(3, @"Off", @"Full", @"Seed Only"));
    AddT(c, &y, w, @"Only Scope", &Config::rageOnlyScope);
    AddT(c, &y, w, @"Force Shot", &Config::rageForceShot);
    AddT(c, &y, w, @"Peek Assist", &Config::ragePeekAssist);
    AddT(c, &y, w, @"Duck Peek", &Config::rageDuckPeek);
    AddT(c, &y, w, @"Quick Peek", &Config::rageQuickPeek);
    AddC(c, &y, w, @"Quick Peek Color", &Config::ragePeekColor);
    AddT(c, &y, w, @"Retreat On Shot", &Config::rageRetreatOnShot);
    AddT(c, &y, w, @"Auto Stop", &Config::rageAutoStop);
    AddT(c, &y, w, @"Double Precision", &Config::rageDoublePrecision);
    AddT(c, &y, w, @"Double Tap", &Config::rageDoubleTap);
    AddP(c, &y, w, @"Double Tap Mode", &Config::rageDoubleTapMode, Opts(2, @"Fast", @"Slow"));
    AddSI(c, &y, w, @"Double Tap Shots", &Config::rageDoubleTapShots, 1, 10);
    AddSI(c, &y, w, @"Max Charge", &Config::rageDoubleTapCharge, 0, 20);
    AddT(c, &y, w, @"Stop On Shift", &Config::rageStopOnShift);
    AddT(c, &y, w, @"Tickbase Shift", &Config::rageTickbaseShift);
    AppendCard(sv, c);

    y = 28; c = Card(@"ANTI-AIM", w);
    AddT(c, &y, w, @"Enabled", &Config::antiAimEnabled);
    AddT(c, &y, w, @"Disable On Use", &Config::aaDisableOnUse);
    AddT(c, &y, w, @"Disable On Freeze", &Config::aaDisableOnFreeze);
    AddP(c, &y, w, @"Yaw Base", &Config::rageYawBase, Opts(2, @"Local View", @"At Targets"));
    AddP(c, &y, w, @"Pitch", &Config::aaPitchMode, Opts(5, @"Disabled", @"Down", @"Up", @"Zero", @"Random"));
    AddS(c, &y, w, @"Pitch Offset", &Config::aaPitchOffset, -90, 90);
    AddP(c, &y, w, @"Yaw", &Config::aaYawMode, Opts(4, @"Backward", @"Static", @"Spin", @"Jitter"));
    AddS(c, &y, w, @"Yaw Offset", &Config::aaYawOffset, -180, 180);
    AddS(c, &y, w, @"Spin Speed", &Config::aaSpinSpeed, 0, 100);
    AddS(c, &y, w, @"Spin Range", &Config::aaSpinRange, 0, 360);
    AddS(c, &y, w, @"Jitter Range", &Config::aaJitterRange, 0, 180);
    AddS(c, &y, w, @"Jitter Speed", &Config::aaJitterSpeed, 0, 100);
    AddT(c, &y, w, @"Random Jitter", &Config::aaRandomJitter);
    AddP(c, &y, w, @"Modifier", &Config::aaModifier, Opts(2, @"Off", @"Degree"));
    AddS(c, &y, w, @"Degree", &Config::aaModifierDegree, -180, 180);
    AddC(c, &y, w, @"Color", &Config::aaColor);
    AddT(c, &y, w, @"Free Stand", &Config::aaFreeStand);
    AddT(c, &y, w, @"Avoid Backstab", &Config::aaAvoidBackstab);
    AddT(c, &y, w, @"Manual Left", &Config::aaManualLeft);
    AddT(c, &y, w, @"Manual Right", &Config::aaManualRight);
    AddT(c, &y, w, @"Mouse Override", &Config::aaMouseOverride);
    AddS(c, &y, w, @"Mouse Speed", &Config::aaMouseSpeed, 0, 10);
    AddT(c, &y, w, @"Return To Base", &Config::aaMouseReturn);
    AppendCard(sv, c);
}

- (void)buildLegitPage:(UIScrollView*)sv {
    CGFloat w = sv.bounds.size.width, y = 28;
    UIView* c = Card(@"AIMBOT (LIVE)", w);
    AddT(c, &y, w, @"Aim Assist", &Config::aimAssist);
    AddP(c, &y, w, @"Aim Part", &Config::aimPart, Opts(2, @"Head", @"Chest"));
    AddS(c, &y, w, @"Gain", &Config::aimGain, 0.05f, 2.0f);
    AddS(c, &y, w, @"Max Deg/Tick", &Config::aimMaxDegPerTick, 0.5f, 30.0f);
    AddS(c, &y, w, @"Head Height", &Config::headHeight, 0.5f, 2.2f);
    AddS(c, &y, w, @"Head Bias", &Config::aimHeadBias, -0.5f, 0.5f);
    AddT(c, &y, w, @"Ignore Teammates", &Config::aimIgnoreTeammates);
    AppendCard(sv, c);

    y = 28; c = Card(@"AIMBOT", w);
    AddP(c, &y, w, @"Weapon", &Config::legitWeapon,
         Opts(7, @"Global", @"Pistols", @"SMGs", @"Rifles", @"Shotguns", @"Snipers", @"LMGs"));
    AddT(c, &y, w, @"Enabled", &Config::legitAimEnabled);
    AddS(c, &y, w, @"Field of View", &Config::legitAimFov, 0, 300);
    AddS(c, &y, w, @"Smoothing", &Config::legitSmoothing, 0, 1);
    AddS(c, &y, w, @"Humanize", &Config::legitHumanize, 0, 1);
    AddT(c, &y, w, @"Recoil Horizontal", &Config::legitRecoilH);
    AddS(c, &y, w, @"  Horizontal", &Config::legitRecoilHValue, 0, 10);
    AddT(c, &y, w, @"Recoil Vertical", &Config::legitRecoilV);
    AddS(c, &y, w, @"  Vertical", &Config::legitRecoilVValue, 0, 10);
    AddP(c, &y, w, @"Target", &Config::legitTarget, Opts(4, @"Head", @"Neck", @"Chest", @"Nearest"));
    AddT(c, &y, w, @"Auto Wall", &Config::legitAutoWall);
    AddT(c, &y, w, @"Multi Point", &Config::legitMultiPoint);
    AddT(c, &y, w, @"Lethal Only", &Config::legitLethalOnly);
    AddS(c, &y, w, @"Min Damage", &Config::legitMinDamage, 0, 200);
    AddP(c, &y, w, @"Walls", &Config::legitWalls, Opts(3, @"Block", @"Penetrate", @"Ignore"));
    AddT(c, &y, w, @"Airborne", &Config::legitAirborne);
    AddS(c, &y, w, @"Reaction Time", &Config::legitReactionTime, 0, 500);
    AddT(c, &y, w, @"Visible Only", &Config::legitVisibleOnly);
    AddT(c, &y, w, @"Smoke Check", &Config::legitSmokeCheck);
    AddT(c, &y, w, @"Flash Check", &Config::legitFlashCheck);
    AppendCard(sv, c);

    y = 28; c = Card(@"TRIGGERBOT", w);
    AddT(c, &y, w, @"Enabled", &Config::triggerEnabled);
    AddS(c, &y, w, @"Delay", &Config::triggerDelay, 0, 500);
    AddS(c, &y, w, @"Hit Chance", &Config::triggerHitChance, 0, 100);
    AddT(c, &y, w, @"Magnet", &Config::triggerMagnet);
    AddT(c, &y, w, @"Smoke Check", &Config::trigSmoke);
    AddT(c, &y, w, @"Flash Check", &Config::trigFlash);
    AddT(c, &y, w, @"Auto Wall", &Config::trigAutoWall);
    AddT(c, &y, w, @"Lethal Only", &Config::trigLethalOnly);
    AddS(c, &y, w, @"Min Damage", &Config::triggerMinDamageVal, 0, 200);
    AddT(c, &y, w, @"Auto Stop", &Config::trigAutoStop);
    AddP(c, &y, w, @"Seed", &Config::triggerSeed, Opts(3, @"None", @"Restricted", @"Unrestricted"));
    AppendCard(sv, c);

    y = 28; c = Card(@"BACKTRACK", w);
    AddT(c, &y, w, @"Enabled", &Config::backtrackEnabled);
    AddS(c, &y, w, @"Time", &Config::backtrackTime, 0, 500);
    AppendCard(sv, c);
}

- (void)buildVisPage:(UIScrollView*)sv {
    CGFloat w = sv.bounds.size.width, y = 28;
    UIView* c = Card(@"VISUALS", w);
    AddT(c, &y, w, @"Wallhack", &Config::wallhack, ^(bool on){ Features::SetWallhack(on); });
    AddT(c, &y, w, @"No Culling", &Config::noCulling, ^(bool on){ Features::SetNoCulling(on); });
    AddT(c, &y, w, @"Box", &Config::espBox);
    AddT(c, &y, w, @"Health", &Config::espHealth);
    AddT(c, &y, w, @"Name", &Config::espName);
    AddT(c, &y, w, @"Distance", &Config::espDistance);
    AddT(c, &y, w, @"Team Check", &Config::espTeamCheck);
    AddS(c, &y, w, @"Max Distance", &Config::espMaxDistance, 10, 500);
    AddC(c, &y, w, @"Enemy Color", &Config::colorEnemy);
    AddC(c, &y, w, @"Team Color", &Config::colorTeam);
    AddS(c, &y, w, @"Refresh", &Config::whRefreshSec, 0.05f, 2.0f);
    AddT(c, &y, w, @"Hit Marker", &Config::hitSound);
    AddC(c, &y, w, @"Hit Marker Color", &Config::hitMarkerColor);
    AddC(c, &y, w, @"Tracer Local", &Config::tracerLocalColor);
    AddC(c, &y, w, @"Tracer Enemy", &Config::tracerEnemyColor);
    AddC(c, &y, w, @"Tracer Team", &Config::tracerTeamColor);
    AppendCard(sv, c);
}

- (void)buildMiscPage:(UIScrollView*)sv {
    CGFloat w = sv.bounds.size.width, y = 28;
    UIView* c = Card(@"MOVEMENT", w);
    AddT(c, &y, w, @"Bunny Hop", &Config::bunnyHop);
    AddT(c, &y, w, @"Air Strafe", &Config::airStrafe);
    AddT(c, &y, w, @"Avoid Collisions", &Config::strafeAvoidCollision);
    AddT(c, &y, w, @"View Angles", &Config::strafeViewAngles);
    AddT(c, &y, w, @"Movement Keys", &Config::strafeMovementKeys);
    AddT(c, &y, w, @"Only While Holding Jump", &Config::strafeHoldJump);
    AddT(c, &y, w, @"Stop On Shift", &Config::strafeStopShift);
    AddT(c, &y, w, @"Stop On Key Release", &Config::strafeStopRelease);
    AddT(c, &y, w, @"Subtick Mode", &Config::strafeSubtick);
    AddT(c, &y, w, @"Strafe Bot", &Config::strafeBot);
    AddS(c, &y, w, @"Turn Speed", &Config::turnSpeed, 0, 20);
    AddT(c, &y, w, @"Jump Bug", &Config::jumpBug);
    AddP(c, &y, w, @"Jump Bug Mode", &Config::jumpBugMode, Opts(2, @"Always", @"On Key"));
    AddT(c, &y, w, @"Only On Landing", &Config::jumpBugOnLanding);
    AddT(c, &y, w, @"No Fall Damage", &Config::noFallDamage);
    AddT(c, &y, w, @"Standalone Quick Stop", &Config::standaloneQuickStop);
    AddT(c, &y, w, @"Strafe Assist", &Config::strafeAssist);
    AddT(c, &y, w, @"Edge Jump", &Config::edgeJump);
    AddT(c, &y, w, @"Slow Walk", &Config::slowWalk);
    AddS(c, &y, w, @"Slow Walk Speed", &Config::slowWalkSpeed, 0, 1);
    AddT(c, &y, w, @"Randomize", &Config::slowWalkRandomize);
    AddT(c, &y, w, @"Fast Ladder", &Config::fastLadder);
    AddT(c, &y, w, @"Air Duck", &Config::airDuck);
    AppendCard(sv, c);

    y = 28; c = Card(@"FEATURES", w);
    AddT(c, &y, w, @"Quick Switch", &Config::quickSwitch);
    AddT(c, &y, w, @"Super Toss", &Config::superToss);
    AddT(c, &y, w, @"Knife Bot", &Config::knifeBot);
    AddT(c, &y, w, @"Prevent AFK Kick", &Config::preventAfk);
    AddT(c, &y, w, @"Hit Sound", &Config::hitSound);
    AddS(c, &y, w, @"Hit Volume", &Config::hitSoundVolume, 0, 1);
    AddT(c, &y, w, @"Kill Sound", &Config::killSound);
    AddS(c, &y, w, @"Kill Volume", &Config::killSoundVolume, 0, 1);
    AddT(c, &y, w, @"Auto Purchase: Primary", &Config::autoBuyPrimary);
    AddT(c, &y, w, @"Auto Purchase: Secondary", &Config::autoBuySecondary);
    AddT(c, &y, w, @"Auto Purchase: Utility", &Config::autoBuyUtility);
    AddT(c, &y, w, @"Auto Grenade Release", &Config::autoGrenade);
    AddS(c, &y, w, @"  Minimum Damage", &Config::autoGrenadeMinDamage, 0, 200);
    AddT(c, &y, w, @"Auto-Accept Matchmaking", &Config::autoAccept);
    AppendCard(sv, c);

    y = 28; c = Card(@"LOG EVENTS", w);
    AddT(c, &y, w, @"Damage Dealt", &Config::logDamageDealt); AddC(c, &y, w, @"  Color", &Config::logColorDealt);
    AddT(c, &y, w, @"Damage Taken", &Config::logDamageTaken); AddC(c, &y, w, @"  Color", &Config::logColorTaken);
    AddT(c, &y, w, @"Purchases", &Config::logPurchases);     AddC(c, &y, w, @"  Color", &Config::logColorBuy);
    AddT(c, &y, w, @"Bomb", &Config::logBomb);               AddC(c, &y, w, @"  Color", &Config::logColorBomb);
    AddT(c, &y, w, @"Misses", &Config::logMisses);           AddC(c, &y, w, @"  Color", &Config::logColorMiss);
    AppendCard(sv, c);

    y = 28; c = Card(@"IDENTITY", w);
    AddT(c, &y, w, @"Override Name", &Config::overrideName);
    AddF(c, &y, w, @"Name", @"name", Cfg().identityName, sizeof(Cfg().identityName), nullptr);
    AddT(c, &y, w, @"Clan Tag", &Config::clanTag);
    AddF(c, &y, w, @"Tag", @"tag", Cfg().identityTag, sizeof(Cfg().identityTag), nullptr);
    AddT(c, &y, w, @"Tag Animation", &Config::tagAnimation);
    AppendCard(sv, c);

    y = 28; c = Card(@"CHAT", w);
    AddT(c, &y, w, @"Kill Say", &Config::killSay);
    AddF(c, &y, w, @"Kill Message", @"message", Cfg().killSayText, sizeof(Cfg().killSayText), nullptr);
    AddT(c, &y, w, @"Death Say", &Config::deathSay);
    AddF(c, &y, w, @"Death Message", @"message", Cfg().deathSayText, sizeof(Cfg().deathSayText), nullptr);
    AppendCard(sv, c);
}

- (void)buildAmbPage:(UIScrollView*)sv {
    CGFloat w = sv.bounds.size.width, y = 28;
    UIView* c = Card(@"MAP SELECTION", w);
    AddP(c, &y, w, @"Map", &Config::ambMap,
         Opts(5, @"Global", @"Mirage", @"Dust", @"Inferno", @"Nuke"));
    AddB(c, &y, w, @"Reset Global", ^{ /* FILL: per-map preset storage */ });
    AddB(c, &y, w, @"Copy From Global", ^{ /* FILL */ });
    AddB(c, &y, w, @"Delete Map", ^{ /* FILL */ });
    AddB(c, &y, w, @"Add Current Map", ^{ /* FILL */ });
    AppendCard(sv, c);

    y = 28; c = Card(@"EFFECTS / PRESETS", w);
    AddP(c, &y, w, @"Preset", &Config::ambPreset,
         Opts(6, @"Midnight", @"Sunset", @"Storm", @"Neon", @"Winter", @"Clear Everything"));
    AddT(c, &y, w, @"Nightmode", &Config::ambNight); AddC(c, &y, w, @"  Color", &Config::ambNightColor);
    AddS(c, &y, w, @"  Darkness", &Config::ambDarkness, 0, 1);
    AddT(c, &y, w, @"Fullbright", &Config::ambFullbright); AddC(c, &y, w, @"  Color", &Config::ambFullbrightColor);
    AddS(c, &y, w, @"  Intensity", &Config::ambFullbrightInt, 0, 3);
    AddT(c, &y, w, @"Override Sky", &Config::ambSky); AddC(c, &y, w, @"  Color", &Config::ambSkyColor);
    AddP(c, &y, w, @"  Skybox", &Config::ambSkybox, Opts(4, @"Default", @"Clear", @"Night", @"Custom"));
    AddT(c, &y, w, @"Sunlight", &Config::ambSun); AddC(c, &y, w, @"  Color", &Config::ambSunColor);
    AddS(c, &y, w, @"  Intensity", &Config::ambSunInt, 0, 5);
    AddT(c, &y, w, @"Fog", &Config::ambFog); AddC(c, &y, w, @"  Color", &Config::ambFogColor);
    AddS(c, &y, w, @"  Distance", &Config::ambFogDistance, 0, 1000);
    AddS(c, &y, w, @"  Density", &Config::ambFogDensity, 0, 2);
    AddS(c, &y, w, @"  Falloff", &Config::ambFogFalloff, 0, 2);
    AppendCard(sv, c);

    y = 28; c = Card(@"POST PROCESSING", w);
    AddT(c, &y, w, @"Bloom", &Config::ambBloom); AddS(c, &y, w, @"  Amount", &Config::ambBloomAmount, 0, 10);
    AddT(c, &y, w, @"Exposure", &Config::ambExposure); AddS(c, &y, w, @"  Level", &Config::ambExposureLevel, 0, 5);
    AddT(c, &y, w, @"Depth of Field", &Config::ambDof);
    AddS(c, &y, w, @"  Near", &Config::ambDofNear, 0, 100);
    AddS(c, &y, w, @"  Far", &Config::ambDofFar, 0, 500);
    AppendCard(sv, c);

    y = 28; c = Card(@"WEATHER", w);
    AddT(c, &y, w, @"Rain", &Config::ambRain);
    AddT(c, &y, w, @"Snow", &Config::ambSnow);
    AddT(c, &y, w, @"Stars", &Config::ambStars);
    AddT(c, &y, w, @"Wind", &Config::ambWind);
    AddS(c, &y, w, @"  Strength", &Config::ambWindStrength, 0, 5);
    AddS(c, &y, w, @"  Direction", &Config::ambWindDirection, 0, 360);
    AddS(c, &y, w, @"  Gusts", &Config::ambWindGusts, 0, 5);
    AddT(c, &y, w, @"Lightning", &Config::ambLightning);
    AddS(c, &y, w, @"  Interval", &Config::ambLightInterval, 1, 120);
    AddT(c, &y, w, @"  Strike On Kill", &Config::ambLightStrikeKill);
    AddT(c, &y, w, @"  Sky Flash", &Config::ambLightSkyFlash);
    AddS(c, &y, w, @"  Thunder Volume", &Config::ambLightVolume, 0, 1);
    AddT(c, &y, w, @"Wet Surfaces", &Config::ambWet);
    AddS(c, &y, w, @"  Wetness", &Config::ambWetness, 0, 1);
    AppendCard(sv, c);

    y = 28; c = Card(@"REMOVALS", w);
    AddT(c, &y, w, @"Fog", &Config::remFog);
    AddT(c, &y, w, @"Lighting", &Config::remLighting);
    AddT(c, &y, w, @"Post Processing", &Config::remPost);
    AddT(c, &y, w, @"Shadows", &Config::remShadows);
    AddT(c, &y, w, @"Skybox", &Config::remSkybox);
    AddT(c, &y, w, @"Particles", &Config::remParticles);
    AppendCard(sv, c);
}

- (void)buildInvPage:(UIScrollView*)sv {
    CGFloat w = sv.bounds.size.width, y = 28;
    UIView* c = Card(@"INVENTORY CHANGER", w);
    AddT(c, &y, w, @"Skin Changer", &Config::skinChanger, ^(bool on){ Features::SetSkinChanger(on); });
    AddF(c, &y, w, @"Weapon Skin ID", @"ak47_asiimov", Cfg().invWeaponId,
         sizeof(Cfg().invWeaponId), nullptr);
    AddB(c, &y, w, @"Apply Weapon Skin", ^{
        SetSkinId(Cfg().invWeaponId);
        Features::SetSkinChanger(Cfg().skinChanger);
        SaveConfig();
    });
    AddT(c, &y, w, @"StatTrack", &Config::invStattrack);
    AddT(c, &y, w, @"Stickers", &Config::invStickers);
    AddT(c, &y, w, @"Graffiti", &Config::invGraffiti);
    AddT(c, &y, w, @"Knife", &Config::invKnife);
    AddF(c, &y, w, @"Knife Skin ID", @"knife_default", Cfg().invKnifeId,
         sizeof(Cfg().invKnifeId), nullptr);
    AddT(c, &y, w, @"Gloves", &Config::invGloves);
    AddF(c, &y, w, @"Gloves Skin ID", @"ctgloves", Cfg().invGlovesId,
         sizeof(Cfg().invGlovesId), nullptr);
    AppendCard(sv, c);
}

- (void)buildCfgPage:(UIScrollView*)sv {
    CGFloat w = sv.bounds.size.width, y = 28;
    UIView* c = Card(@"PRESETS", w);
    static char presetBuf[64] = "";
    AddF(c, &y, w, @"Preset Name", @"name", presetBuf, sizeof(presetBuf), &_cfgName);
    AddB(c, &y, w, @"Save Preset", ^{
        SaveNamedConfig(_cfgName.text.UTF8String ?: "");
        [self reloadList];
    });
    AddB(c, &y, w, @"Load Preset", ^{
        if (LoadNamedConfig(_cfgName.text.UTF8String ?: "")) [self refresh];
    });
    AddB(c, &y, w, @"Delete Preset", ^{
        DeleteNamedConfig(_cfgName.text.UTF8String ?: "");
        [self reloadList];
    });
    _cfgList = MakeLabel(@"", 11, TextDim(), UIFontWeightRegular);
    _cfgList.frame = CGRectMake(12, y, w - 24, 44);
    _cfgList.numberOfLines = 2;
    [c addSubview:_cfgList];
    y += 48; c.frame = CGRectMake(0, 0, w, y + 4);
    AppendCard(sv, c);

    y = 28; c = Card(@"UI / RUNTIME", w);
    AddSI(c, &y, w, @"Tick (ms)", &Config::tickMs, 1, 50);
    AddT(c, &y, w, @"Verbose Log", &Config::uiVerbose);
    AddT(c, &y, w, @"Dump Once", &Config::uiDumpOnce);
    AddT(c, &y, w, @"Menu On Launch", &Config::showMenu);
    AddT(c, &y, w, @"Hide Circle", &Config::fabHidden);
    AddB(c, &y, w, @"Reset Defaults", ^{ ResetDefaults(); [self refresh]; });
    AddB(c, &y, w, @"Save Now", ^{ SaveConfig(); });
    AppendCard(sv, c);
    [self reloadList];
}

- (void)reloadList {
    if (!_cfgList) return;
    auto names = ListNamedConfigs();
    if (names.empty()) { _cfgList.text = @"(no saved presets)"; return; }
    NSMutableString* s = [NSMutableString string];
    for (size_t i = 0; i < names.size() && i < 4; ++i)
        [s appendFormat:@"%@%s", i ? @"\n" : @"", names[i].c_str()];
    _cfgList.text = s;
}

- (void)refresh {
    for (UIScrollView* sv in _pages) {
        for (UIView* v in [sv.subviews copy]) [v removeFromSuperview];
    }
    [_pages removeAllObjects];
    [self buildPages];
}

- (void)selectTab:(NSInteger)index {
    _active = MIN(MAX(index, 0), (NSInteger)_pages.count - 1);
    for (NSInteger i = 0; i < _pages.count; ++i) {
        _pages[i].hidden = (i != _active);
        UIButton* b = _tabs[i];
        b.backgroundColor = (i == _active)
            ? [Accent() colorWithAlphaComponent:0.35]
            : [UIColor colorWithWhite:1 alpha:0.05];
    }
}

- (void)updateStatusWithText:(NSString*)text { _status.text = text; }

@end

// ---------------------------------------------------------------- driver

@interface CFDriver : NSObject
@property(nonatomic, strong) CADisplayLink* link;
@property(nonatomic, weak) CFEspView* esp;
@end

static int gFrames = 0;

@implementation CFDriver
- (void)tick:(CADisplayLink*)link {
    Features::Tick();   // one snapshot per tick, ESP items rebuilt inside
    ++gFrames;
    if (gFrames % 12 == 0 && _esp) [_esp setNeedsDisplay];
    if (gFrames % 48 == 0) RefreshStatusLine();
}
@end

static UIWindow* gWindow = nil;
static CFDriver* gDriver = nil;

void RefreshStatusLine() {
    CFPanel* p = (CFPanel*)[gWindow.rootViewController.view viewWithTag:99];
    if (!p) return;
    Registry& r = Reg();
    Snapshot& s = Snap();
    NSString* text = [NSString stringWithFormat:@"pc %zu hull %zu ent %zu\n%@%@",
        r.controllers.Size(), r.hulls.Size(), s.entities.size(),
        s.localController ? @"local ok " : @"local - ",
        s.localAiming ? @"aim ok" : @"aim -"];
    [p updateStatusWithText:text];
}

void PresentMenu() {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (gWindow) return;
        UIWindowScene* scene = nil;
        for (UIScene* s in UIApplication.sharedApplication.connectedScenes)
            if ([s isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene*)s; break; }
        if (!scene) { Log("[menu] no window scene yet"); return; }

        gWindow = [[UIWindow alloc] initWithWindowScene:scene];
        gWindow.frame = UIScreen.mainScreen.bounds;
        gWindow.windowLevel = UIWindowLevelAlert + 1;
        gWindow.backgroundColor = UIColor.clearColor;
        UIViewController* vc = [[UIViewController alloc] init];
        CFPassthroughView* root = [[CFPassthroughView alloc] initWithFrame:gWindow.bounds];
        root.backgroundColor = UIColor.clearColor;
        root.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        vc.view = root;
        gWindow.rootViewController = vc;

        CFEspView* esp = [[CFEspView alloc] initWithFrame:root.bounds];
        esp.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [root addSubview:esp];

        CGFloat w = MIN(root.bounds.size.width - 24, 430);
        CGFloat h = MIN(root.bounds.size.height - 140, 600);
        CFPanel* panel = [[CFPanel alloc] initWithFrame:CGRectMake((root.bounds.size.width - w) / 2, 76, w, h)];
        panel.tag = 99;
        panel.hidden = YES;
        [root addSubview:panel];

        CGFloat fs = Cfg().fabSize > 24 ? Cfg().fabSize : 56;
        CFFab* fab = [[CFFab alloc] initWithSize:fs];
        CGFloat fx = Cfg().fabX >= 0 ? Cfg().fabX : root.bounds.size.width - fs - 14;
        CGFloat fy = Cfg().fabY >= 0 ? Cfg().fabY : 96;
        fab.frame = CGRectMake(fx, fy, fs, fs);
        fab.onTap = ^{ panel.hidden = !panel.hidden; };
        [root addSubview:fab];
        [fab applyHiddenState:Cfg().fabHidden];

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
