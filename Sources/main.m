#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import <Carbon/Carbon.h>

static NSString * const MPBundleIdentifier = @"local.codex.mousepilot";
static NSString * const MPEnabledKey = @"MousePilotEnabled";
static NSString * const MPButtonOneKey = @"ButtonOneNumber";
static NSString * const MPButtonTwoKey = @"ButtonTwoNumber";
static NSString * const MPActionOneKey = @"ButtonOneAction";
static NSString * const MPActionTwoKey = @"ButtonTwoAction";

typedef NS_ENUM(NSInteger, MPAction) {
    MPActionPassThrough = 0,
    MPActionPreviousDesktop,
    MPActionNextDesktop,
    MPActionBack,
    MPActionForward,
    MPActionMissionControl,
    MPActionAppExpose,
    MPActionShowDesktop,
    MPActionSwitchApp,
    MPActionSpotlight,
};

typedef struct {
    CGKeyCode keyCode;
    CGEventFlags flags;
    BOOL valid;
} MPShortcut;

typedef int32_t MPCGSSymbolicHotKey;
typedef uint32_t MPCGSModifierFlags;

CG_EXTERN bool CGSIsSymbolicHotKeyEnabled(MPCGSSymbolicHotKey hotKey);
CG_EXTERN CGError CGSGetSymbolicHotKeyValue(MPCGSSymbolicHotKey hotKey,
                                             unichar *keyEquivalent,
                                             CGKeyCode *virtualKeyCode,
                                             MPCGSModifierFlags *modifiers);

static NSArray<NSString *> *MPActionTitles(void) {
    static NSArray<NSString *> *titles;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        titles = @[
            @"Pass Through",
            @"Previous Desktop",
            @"Next Desktop",
            @"Back",
            @"Forward",
            @"Mission Control",
            @"App Exposé",
            @"Show Desktop",
            @"Switch App",
            @"Spotlight",
        ];
    });
    return titles;
}

static MPShortcut MPShortcutForAction(MPAction action) {
    switch (action) {
        case MPActionPreviousDesktop: return (MPShortcut){ kVK_LeftArrow, kCGEventFlagMaskControl, YES };
        case MPActionNextDesktop: return (MPShortcut){ kVK_RightArrow, kCGEventFlagMaskControl, YES };
        case MPActionBack: return (MPShortcut){ kVK_ANSI_LeftBracket, kCGEventFlagMaskCommand, YES };
        case MPActionForward: return (MPShortcut){ kVK_ANSI_RightBracket, kCGEventFlagMaskCommand, YES };
        case MPActionMissionControl: return (MPShortcut){ kVK_UpArrow, kCGEventFlagMaskControl, YES };
        case MPActionAppExpose: return (MPShortcut){ kVK_DownArrow, kCGEventFlagMaskControl, YES };
        case MPActionShowDesktop: return (MPShortcut){ kVK_F11, kCGEventFlagMaskSecondaryFn, YES };
        case MPActionSwitchApp: return (MPShortcut){ kVK_Tab, kCGEventFlagMaskCommand, YES };
        case MPActionSpotlight: return (MPShortcut){ kVK_Space, kCGEventFlagMaskCommand, YES };
        case MPActionPassThrough: return (MPShortcut){ 0, 0, NO };
    }
    return (MPShortcut){ 0, 0, NO };
}

static MPCGSSymbolicHotKey MPSymbolicHotKeyForAction(MPAction action) {
    switch (action) {
        case MPActionMissionControl: return 32;
        case MPActionAppExpose: return 33;
        case MPActionShowDesktop: return 36;
        case MPActionSpotlight: return 64;
        case MPActionSwitchApp: return 71;
        case MPActionPreviousDesktop: return 79;
        case MPActionNextDesktop: return 81;
        case MPActionPassThrough:
        case MPActionBack:
        case MPActionForward: return -1;
    }
    return -1;
}

static MPShortcut MPResolvedShortcutForAction(MPAction action) {
    MPCGSSymbolicHotKey symbolicHotKey = MPSymbolicHotKeyForAction(action);
    if (symbolicHotKey >= 0 && CGSIsSymbolicHotKeyEnabled(symbolicHotKey)) {
        unichar keyEquivalent = 0;
        CGKeyCode keyCode = 0;
        MPCGSModifierFlags modifiers = 0;
        CGError result = CGSGetSymbolicHotKeyValue(symbolicHotKey, &keyEquivalent, &keyCode, &modifiers);
        if (result == kCGErrorSuccess && keyCode != UINT16_MAX) {
            return (MPShortcut){ keyCode, (CGEventFlags)modifiers, YES };
        }
    }

    MPShortcut fallback = MPShortcutForAction(action);
    if (action == MPActionPreviousDesktop || action == MPActionNextDesktop ||
        action == MPActionMissionControl || action == MPActionAppExpose) {
        // Physical arrow-key events include the Function bit on macOS. The symbolic
        // Space hotkeys normally require this bit in addition to Control.
        fallback.flags |= kCGEventFlagMaskSecondaryFn;
    }
    return fallback;
}

static NSInteger MPSlotForPhysicalButton(NSInteger buttonNumber, NSInteger firstButton, NSInteger secondButton) {
    if (buttonNumber == firstButton) return 1;
    if (buttonNumber == secondButton) return 2;
    return 0;
}

static NSColor *MPColor(NSUInteger hex) {
    return [NSColor colorWithSRGBRed:((hex >> 16) & 0xff) / 255.0
                               green:((hex >> 8) & 0xff) / 255.0
                                blue:(hex & 0xff) / 255.0
                               alpha:1.0];
}

static void MPRegisterDefaults(void) {
    [[NSUserDefaults standardUserDefaults] registerDefaults:@{
        MPEnabledKey: @YES,
        MPButtonOneKey: @4,
        MPButtonTwoKey: @5,
        MPActionOneKey: @(MPActionPreviousDesktop),
        MPActionTwoKey: @(MPActionNextDesktop),
    }];
}

@interface MPRouteView : NSView
@property(nonatomic) BOOL active;
@end

@implementation MPRouteView
- (BOOL)isFlipped { return YES; }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSColor *color = self.active ? MPColor(0x34D8FF) : MPColor(0xAAB8CA);
    [color setStroke];
    NSBezierPath *path = [NSBezierPath bezierPath];
    path.lineWidth = self.active ? 2.5 : 1.5;
    CGFloat y = NSMidY(self.bounds);
    [path moveToPoint:NSMakePoint(3, y)];
    [path lineToPoint:NSMakePoint(NSWidth(self.bounds) - 3, y)];
    [path stroke];

    [color setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(0, y - 3, 6, 6)] fill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSWidth(self.bounds) - 6, y - 3, 6, 6)] fill];
}
@end

@interface MPAppController : NSObject <NSApplicationDelegate, NSWindowDelegate>
@property(nonatomic, strong) NSWindow *window;
@property(nonatomic, strong) NSSwitch *enabledSwitch;
@property(nonatomic, strong) NSSwitch *loginSwitch;
@property(nonatomic, strong) NSTextField *statusLabel;
@property(nonatomic, strong) NSTextField *statusDetailLabel;
@property(nonatomic, strong) NSView *statusDot;
@property(nonatomic, strong) NSButton *permissionButton;
@property(nonatomic, strong) NSTextField *buttonOneLabel;
@property(nonatomic, strong) NSTextField *buttonTwoLabel;
@property(nonatomic, strong) NSPopUpButton *actionOnePopup;
@property(nonatomic, strong) NSPopUpButton *actionTwoPopup;
@property(nonatomic, strong) NSButton *detectOneButton;
@property(nonatomic, strong) NSButton *detectTwoButton;
@property(nonatomic, strong) MPRouteView *routeOne;
@property(nonatomic, strong) MPRouteView *routeTwo;
@property(nonatomic, strong) NSStatusItem *statusItem;
@property(nonatomic, strong) NSMenuItem *statusMenuItem;
@property(nonatomic, strong) NSMenuItem *enabledMenuItem;
@property(nonatomic, strong) NSTimer *healthTimer;
@property(nonatomic, strong) NSTimer *detectTimer;
@property(nonatomic, copy) NSString *lastEventSummary;
@property(nonatomic, strong) NSDate *lastEventDate;
@property(nonatomic) NSInteger detectingSlot;
@property(nonatomic) CFMachPortRef eventTap;
@property(nonatomic) CFRunLoopSourceRef eventTapSource;
@property(nonatomic) BOOL eventTapFailed;
- (BOOL)handleMouseEventType:(CGEventType)type event:(CGEventRef)event;
@end

static CGEventRef MPMouseEventCallback(CGEventTapProxy proxy, CGEventType type, CGEventRef event, void *userInfo) {
    (void)proxy;
    MPAppController *controller = (__bridge MPAppController *)userInfo;
    if (type == kCGEventTapDisabledByTimeout || type == kCGEventTapDisabledByUserInput) {
        if (controller.eventTap) CGEventTapEnable(controller.eventTap, true);
        return event;
    }
    return [controller handleMouseEventType:type event:event] ? NULL : event;
}

@implementation MPAppController

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    MPRegisterDefaults();
    [self buildApplicationMenu];
    [self buildStatusItem];
    [self buildWindow];
    [self refreshInterface];

    self.healthTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                       target:self
                                                     selector:@selector(refreshHealth)
                                                     userInfo:nil
                                                      repeats:YES];
    [self refreshHealth];

    BOOL backgroundLaunch = [[[NSProcessInfo processInfo] arguments] containsObject:@"--background"];
    if (backgroundLaunch) {
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    } else {
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        [self showWindow:nil];
    }
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [self stopEventTap];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender {
    (void)sender;
    return NO;
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    (void)sender;
    if (!flag) [self showWindow:nil];
    return YES;
}

- (void)buildApplicationMenu {
    NSMenu *mainMenu = [[NSMenu alloc] initWithTitle:@"MainMenu"];
    NSMenuItem *appMenuItem = [[NSMenuItem alloc] initWithTitle:@"MousePilot" action:nil keyEquivalent:@""];
    [mainMenu addItem:appMenuItem];
    NSMenu *appMenu = [[NSMenu alloc] initWithTitle:@"MousePilot"];
    [appMenu addItemWithTitle:@"About MousePilot" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
    [appMenu addItem:[NSMenuItem separatorItem]];
    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Quit MousePilot" action:@selector(terminate:) keyEquivalent:@"q"];
    [appMenu addItem:quit];
    appMenuItem.submenu = appMenu;
    NSApp.mainMenu = mainMenu;
}

- (void)buildStatusItem {
    self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];
    NSImage *image = [NSImage imageWithSystemSymbolName:@"computermouse.fill" accessibilityDescription:@"MousePilot"];
    image.template = YES;
    self.statusItem.button.image = image;
    self.statusItem.button.toolTip = @"MousePilot";

    NSMenu *menu = [[NSMenu alloc] initWithTitle:@"MousePilot"];
    self.statusMenuItem = [[NSMenuItem alloc] initWithTitle:@"Checking mouse monitor…" action:nil keyEquivalent:@""];
    self.statusMenuItem.enabled = NO;
    [menu addItem:self.statusMenuItem];
    [menu addItem:[NSMenuItem separatorItem]];
    NSMenuItem *open = [[NSMenuItem alloc] initWithTitle:@"Open MousePilot" action:@selector(showWindow:) keyEquivalent:@","];
    open.target = self;
    [menu addItem:open];
    self.enabledMenuItem = [[NSMenuItem alloc] initWithTitle:@"Enable MousePilot" action:@selector(toggleEnabledFromMenu:) keyEquivalent:@""];
    self.enabledMenuItem.target = self;
    [menu addItem:self.enabledMenuItem];
    [menu addItem:[NSMenuItem separatorItem]];
    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Quit MousePilot" action:@selector(terminate:) keyEquivalent:@"q"];
    [menu addItem:quit];
    self.statusItem.menu = menu;
}

- (NSView *)panelWithColor:(NSColor *)color cornerRadius:(CGFloat)cornerRadius {
    NSView *panel = [[NSView alloc] initWithFrame:NSZeroRect];
    panel.translatesAutoresizingMaskIntoConstraints = NO;
    panel.wantsLayer = YES;
    panel.layer.backgroundColor = color.CGColor;
    panel.layer.cornerRadius = cornerRadius;
    panel.layer.borderWidth = 1.0;
    panel.layer.borderColor = [MPColor(0xDDE6F1) colorWithAlphaComponent:0.75].CGColor;
    return panel;
}

- (NSTextField *)label:(NSString *)text size:(CGFloat)size weight:(NSFontWeight)weight color:(NSColor *)color {
    NSTextField *label = [NSTextField labelWithString:text];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [NSFont systemFontOfSize:size weight:weight];
    label.textColor = color;
    label.maximumNumberOfLines = 2;
    label.lineBreakMode = NSLineBreakByWordWrapping;
    return label;
}

- (void)buildWindow {
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 720, 684)
                                              styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
                                                backing:NSBackingStoreBuffered
                                                  defer:NO];
    self.window.title = @"MousePilot";
    self.window.subtitle = @"Side-button control panel";
    self.window.releasedWhenClosed = NO;
    self.window.delegate = self;
    self.window.movableByWindowBackground = YES;
    self.window.backgroundColor = MPColor(0xF5F8FC);
    [self.window center];

    NSView *root = [[NSView alloc] initWithFrame:self.window.contentView.bounds];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    root.wantsLayer = YES;
    root.layer.backgroundColor = MPColor(0xF5F8FC).CGColor;
    self.window.contentView = root;

    NSStackView *stack = [[NSStackView alloc] initWithFrame:NSZeroRect];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 14;
    [root addSubview:stack];

    NSView *header = [self buildHeaderPanel];
    NSView *status = [self buildStatusPanel];
    NSView *mapping = [self buildMappingPanel];
    NSView *general = [self buildGeneralPanel];
    for (NSView *view in @[header, status, mapping, general]) {
        [stack addArrangedSubview:view];
        [view.widthAnchor constraintEqualToAnchor:stack.widthAnchor].active = YES;
    }

    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:root.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:root.trailingAnchor constant:-24],
        [stack.topAnchor constraintEqualToAnchor:root.topAnchor constant:22],
        [stack.bottomAnchor constraintLessThanOrEqualToAnchor:root.bottomAnchor constant:-22],
        [header.heightAnchor constraintEqualToConstant:124],
        [status.heightAnchor constraintEqualToConstant:64],
        [mapping.heightAnchor constraintEqualToConstant:270],
        [general.heightAnchor constraintEqualToConstant:132],
    ]];
}

- (NSView *)buildHeaderPanel {
    NSView *panel = [self panelWithColor:MPColor(0x0B1730) cornerRadius:22];
    panel.layer.borderWidth = 0;

    NSImageView *icon = [[NSImageView alloc] initWithFrame:NSZeroRect];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.image = [[NSWorkspace sharedWorkspace] iconForFile:NSBundle.mainBundle.bundlePath];
    icon.imageScaling = NSImageScaleProportionallyUpOrDown;
    [panel addSubview:icon];

    NSTextField *title = [self label:@"MousePilot" size:27 weight:NSFontWeightBold color:NSColor.whiteColor];
    NSTextField *subtitle = [self label:@"Route two side buttons to the macOS actions you use most." size:13 weight:NSFontWeightRegular color:MPColor(0xBFD2EA)];
    [panel addSubview:title];
    [panel addSubview:subtitle];

    NSTextField *enabledLabel = [self label:@"Enabled" size:13 weight:NSFontWeightSemibold color:NSColor.whiteColor];
    self.enabledSwitch = [[NSSwitch alloc] initWithFrame:NSZeroRect];
    self.enabledSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.enabledSwitch.target = self;
    self.enabledSwitch.action = @selector(toggleEnabled:);
    self.enabledSwitch.controlSize = NSControlSizeRegular;
    [panel addSubview:enabledLabel];
    [panel addSubview:self.enabledSwitch];

    [NSLayoutConstraint activateConstraints:@[
        [icon.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:22],
        [icon.centerYAnchor constraintEqualToAnchor:panel.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:80],
        [icon.heightAnchor constraintEqualToConstant:80],
        [title.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:18],
        [title.topAnchor constraintEqualToAnchor:panel.topAnchor constant:31],
        [title.trailingAnchor constraintLessThanOrEqualToAnchor:enabledLabel.leadingAnchor constant:-20],
        [subtitle.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [subtitle.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:5],
        [subtitle.widthAnchor constraintLessThanOrEqualToConstant:360],
        [enabledLabel.trailingAnchor constraintEqualToAnchor:self.enabledSwitch.leadingAnchor constant:-10],
        [enabledLabel.centerYAnchor constraintEqualToAnchor:self.enabledSwitch.centerYAnchor],
        [self.enabledSwitch.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-24],
        [self.enabledSwitch.centerYAnchor constraintEqualToAnchor:panel.centerYAnchor],
    ]];
    return panel;
}

- (NSView *)buildStatusPanel {
    NSView *panel = [self panelWithColor:NSColor.whiteColor cornerRadius:16];
    self.statusDot = [[NSView alloc] initWithFrame:NSZeroRect];
    self.statusDot.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusDot.wantsLayer = YES;
    self.statusDot.layer.cornerRadius = 5;
    [panel addSubview:self.statusDot];

    self.statusLabel = [self label:@"Checking permission…" size:13 weight:NSFontWeightSemibold color:MPColor(0x263245)];
    self.statusDetailLabel = [self label:@"" size:11 weight:NSFontWeightRegular color:MPColor(0x66758A)];
    [panel addSubview:self.statusLabel];
    [panel addSubview:self.statusDetailLabel];

    self.permissionButton = [NSButton buttonWithTitle:@"Grant Accessibility" target:self action:@selector(requestAccessibility:)];
    self.permissionButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.permissionButton.bezelStyle = NSBezelStyleRounded;
    self.permissionButton.bezelColor = MPColor(0x1677FF);
    [panel addSubview:self.permissionButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.statusDot.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:18],
        [self.statusDot.centerYAnchor constraintEqualToAnchor:panel.centerYAnchor],
        [self.statusDot.widthAnchor constraintEqualToConstant:10],
        [self.statusDot.heightAnchor constraintEqualToConstant:10],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:self.statusDot.trailingAnchor constant:12],
        [self.statusLabel.topAnchor constraintEqualToAnchor:panel.topAnchor constant:13],
        [self.statusDetailLabel.leadingAnchor constraintEqualToAnchor:self.statusLabel.leadingAnchor],
        [self.statusDetailLabel.topAnchor constraintEqualToAnchor:self.statusLabel.bottomAnchor constant:2],
        [self.permissionButton.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-16],
        [self.permissionButton.centerYAnchor constraintEqualToAnchor:panel.centerYAnchor],
    ]];
    return panel;
}

- (NSView *)buildMappingPanel {
    NSView *panel = [self panelWithColor:NSColor.whiteColor cornerRadius:18];
    NSTextField *eyebrow = [self label:@"BUTTON MAPPINGS" size:11 weight:NSFontWeightBold color:MPColor(0x1677FF)];
    NSTextField *detail = [self label:@"Defaults: Button 4 moves left, Button 5 moves right. Detect either one if your mouse reports different numbers." size:12 weight:NSFontWeightRegular color:MPColor(0x66758A)];
    [panel addSubview:eyebrow];
    [panel addSubview:detail];

    NSView *rowOne = [self mappingRowForSlot:1];
    NSView *rowTwo = [self mappingRowForSlot:2];
    [panel addSubview:rowOne];
    [panel addSubview:rowTwo];

    NSButton *swap = [NSButton buttonWithTitle:@"⇄  Swap actions" target:self action:@selector(swapActions:)];
    swap.translatesAutoresizingMaskIntoConstraints = NO;
    swap.bezelStyle = NSBezelStyleRounded;
    [panel addSubview:swap];

    [NSLayoutConstraint activateConstraints:@[
        [eyebrow.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:20],
        [eyebrow.topAnchor constraintEqualToAnchor:panel.topAnchor constant:17],
        [detail.leadingAnchor constraintEqualToAnchor:eyebrow.leadingAnchor],
        [detail.topAnchor constraintEqualToAnchor:eyebrow.bottomAnchor constant:4],
        [detail.trailingAnchor constraintLessThanOrEqualToAnchor:panel.trailingAnchor constant:-20],
        [rowOne.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:18],
        [rowOne.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-18],
        [rowOne.topAnchor constraintEqualToAnchor:detail.bottomAnchor constant:12],
        [rowOne.heightAnchor constraintEqualToConstant:62],
        [rowTwo.leadingAnchor constraintEqualToAnchor:rowOne.leadingAnchor],
        [rowTwo.trailingAnchor constraintEqualToAnchor:rowOne.trailingAnchor],
        [rowTwo.topAnchor constraintEqualToAnchor:rowOne.bottomAnchor constant:8],
        [rowTwo.heightAnchor constraintEqualToConstant:62],
        [swap.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-20],
        [swap.topAnchor constraintEqualToAnchor:rowTwo.bottomAnchor constant:8],
    ]];
    return panel;
}

- (NSView *)mappingRowForSlot:(NSInteger)slot {
    NSView *row = [self panelWithColor:MPColor(0xF1F6FC) cornerRadius:13];
    row.layer.borderColor = MPColor(0xDFE9F5).CGColor;

    NSTextField *name = [self label:[NSString stringWithFormat:@"Side button %ld", (long)slot]
                               size:13
                             weight:NSFontWeightSemibold
                              color:MPColor(0x263245)];
    [row addSubview:name];

    NSView *pill = [self panelWithColor:MPColor(0x0B1730) cornerRadius:10];
    pill.layer.borderWidth = 0;
    [row addSubview:pill];
    NSTextField *buttonLabel = [self label:@"Button —" size:12 weight:NSFontWeightSemibold color:MPColor(0x34D8FF)];
    buttonLabel.alignment = NSTextAlignmentCenter;
    [pill addSubview:buttonLabel];

    MPRouteView *route = [[MPRouteView alloc] initWithFrame:NSZeroRect];
    route.translatesAutoresizingMaskIntoConstraints = NO;
    route.wantsLayer = YES;
    [row addSubview:route];

    NSPopUpButton *popup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    popup.translatesAutoresizingMaskIntoConstraints = NO;
    popup.tag = slot;
    popup.target = self;
    popup.action = @selector(actionChanged:);
    for (NSInteger action = 0; action < (NSInteger)MPActionTitles().count; action++) {
        [popup addItemWithTitle:MPActionTitles()[action]];
        popup.lastItem.representedObject = @(action);
    }
    [row addSubview:popup];

    NSButton *test = [NSButton buttonWithTitle:@"Test" target:self action:@selector(testAction:)];
    test.translatesAutoresizingMaskIntoConstraints = NO;
    test.tag = slot;
    test.bezelStyle = NSBezelStyleRounded;
    test.toolTip = @"Run this action without pressing the mouse button";
    [row addSubview:test];

    NSButton *detect = [NSButton buttonWithTitle:@"Detect…" target:self action:@selector(beginDetection:)];
    detect.translatesAutoresizingMaskIntoConstraints = NO;
    detect.tag = slot;
    detect.bezelStyle = NSBezelStyleRounded;
    [row addSubview:detect];

    [NSLayoutConstraint activateConstraints:@[
        [name.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:14],
        [name.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [name.widthAnchor constraintEqualToConstant:102],
        [pill.leadingAnchor constraintEqualToAnchor:name.trailingAnchor constant:8],
        [pill.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [pill.widthAnchor constraintEqualToConstant:86],
        [pill.heightAnchor constraintEqualToConstant:34],
        [buttonLabel.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:6],
        [buttonLabel.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-6],
        [buttonLabel.centerYAnchor constraintEqualToAnchor:pill.centerYAnchor],
        [route.leadingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:9],
        [route.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [route.widthAnchor constraintEqualToConstant:38],
        [route.heightAnchor constraintEqualToConstant:18],
        [popup.leadingAnchor constraintEqualToAnchor:route.trailingAnchor constant:9],
        [popup.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [popup.widthAnchor constraintGreaterThanOrEqualToConstant:160],
        [test.leadingAnchor constraintEqualToAnchor:popup.trailingAnchor constant:8],
        [test.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [test.widthAnchor constraintEqualToConstant:48],
        [detect.leadingAnchor constraintEqualToAnchor:test.trailingAnchor constant:8],
        [detect.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-12],
        [detect.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [detect.widthAnchor constraintEqualToConstant:78],
    ]];

    if (slot == 1) {
        self.buttonOneLabel = buttonLabel;
        self.actionOnePopup = popup;
        self.detectOneButton = detect;
        self.routeOne = route;
    } else {
        self.buttonTwoLabel = buttonLabel;
        self.actionTwoPopup = popup;
        self.detectTwoButton = detect;
        self.routeTwo = route;
    }
    return row;
}

- (NSView *)buildGeneralPanel {
    NSView *panel = [self panelWithColor:NSColor.whiteColor cornerRadius:18];
    NSTextField *eyebrow = [self label:@"GENERAL" size:11 weight:NSFontWeightBold color:MPColor(0x1677FF)];
    NSTextField *loginTitle = [self label:@"Start MousePilot at login" size:13 weight:NSFontWeightSemibold color:MPColor(0x263245)];
    NSTextField *loginDetail = [self label:@"Keeps your button mappings available after signing in." size:11 weight:NSFontWeightRegular color:MPColor(0x66758A)];
    self.loginSwitch = [[NSSwitch alloc] initWithFrame:NSZeroRect];
    self.loginSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.loginSwitch.target = self;
    self.loginSwitch.action = @selector(toggleLogin:);
    NSButton *restore = [NSButton buttonWithTitle:@"Restore Defaults" target:self action:@selector(restoreDefaults:)];
    restore.translatesAutoresizingMaskIntoConstraints = NO;
    restore.bezelStyle = NSBezelStyleRounded;
    NSTextField *privacy = [self label:@"MousePilot listens only for the two configured side buttons. It does not record clicks or typing." size:10 weight:NSFontWeightRegular color:MPColor(0x7B8798)];
    privacy.alignment = NSTextAlignmentRight;
    [panel addSubview:eyebrow];
    [panel addSubview:loginTitle];
    [panel addSubview:loginDetail];
    [panel addSubview:self.loginSwitch];
    [panel addSubview:restore];
    [panel addSubview:privacy];

    [NSLayoutConstraint activateConstraints:@[
        [eyebrow.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:20],
        [eyebrow.topAnchor constraintEqualToAnchor:panel.topAnchor constant:16],
        [loginTitle.leadingAnchor constraintEqualToAnchor:eyebrow.leadingAnchor],
        [loginTitle.topAnchor constraintEqualToAnchor:eyebrow.bottomAnchor constant:13],
        [loginDetail.leadingAnchor constraintEqualToAnchor:loginTitle.leadingAnchor],
        [loginDetail.topAnchor constraintEqualToAnchor:loginTitle.bottomAnchor constant:2],
        [self.loginSwitch.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-20],
        [self.loginSwitch.centerYAnchor constraintEqualToAnchor:loginTitle.centerYAnchor constant:6],
        [restore.leadingAnchor constraintEqualToAnchor:panel.leadingAnchor constant:18],
        [restore.bottomAnchor constraintEqualToAnchor:panel.bottomAnchor constant:-14],
        [privacy.trailingAnchor constraintEqualToAnchor:panel.trailingAnchor constant:-20],
        [privacy.centerYAnchor constraintEqualToAnchor:restore.centerYAnchor],
        [privacy.widthAnchor constraintEqualToConstant:390],
    ]];
    return panel;
}

- (void)showWindow:(id)sender {
    (void)sender;
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}

- (void)toggleEnabled:(NSSwitch *)sender {
    [[NSUserDefaults standardUserDefaults] setBool:(sender.state == NSControlStateValueOn) forKey:MPEnabledKey];
    [self refreshHealth];
}

- (void)toggleEnabledFromMenu:(id)sender {
    (void)sender;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults setBool:![defaults boolForKey:MPEnabledKey] forKey:MPEnabledKey];
    [self refreshInterface];
    [self refreshHealth];
}

- (void)actionChanged:(NSPopUpButton *)sender {
    NSInteger action = [sender.selectedItem.representedObject integerValue];
    NSString *key = sender.tag == 1 ? MPActionOneKey : MPActionTwoKey;
    [[NSUserDefaults standardUserDefaults] setInteger:action forKey:key];
    [self refreshInterface];
}

- (void)testAction:(NSButton *)sender {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    MPAction action = (MPAction)[defaults integerForKey:(sender.tag == 1 ? MPActionOneKey : MPActionTwoKey)];
    if (action == MPActionPassThrough) {
        self.lastEventSummary = @"Test: Pass Through sends no shortcut";
    } else {
        self.lastEventSummary = [NSString stringWithFormat:@"Test sent → %@", MPActionTitles()[action]];
        [self performAction:action];
    }
    self.lastEventDate = NSDate.date;
    [self refreshHealth];
}

- (void)swapActions:(id)sender {
    (void)sender;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSInteger first = [defaults integerForKey:MPActionOneKey];
    NSInteger second = [defaults integerForKey:MPActionTwoKey];
    [defaults setInteger:second forKey:MPActionOneKey];
    [defaults setInteger:first forKey:MPActionTwoKey];
    [self refreshInterface];
}

- (void)restoreDefaults:(id)sender {
    (void)sender;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults setBool:YES forKey:MPEnabledKey];
    [defaults setInteger:4 forKey:MPButtonOneKey];
    [defaults setInteger:5 forKey:MPButtonTwoKey];
    [defaults setInteger:MPActionPreviousDesktop forKey:MPActionOneKey];
    [defaults setInteger:MPActionNextDesktop forKey:MPActionTwoKey];
    [self cancelDetection];
    [self refreshInterface];
    [self refreshHealth];
}

- (void)beginDetection:(NSButton *)sender {
    if (!AXIsProcessTrusted()) {
        [self requestAccessibility:nil];
        return;
    }
    self.detectingSlot = sender.tag;
    [self.detectTimer invalidate];
    self.detectTimer = [NSTimer scheduledTimerWithTimeInterval:8.0
                                                       target:self
                                                     selector:@selector(detectionTimedOut:)
                                                     userInfo:nil
                                                      repeats:NO];
    [self refreshInterface];
    self.statusLabel.stringValue = [NSString stringWithFormat:@"Press side button %ld now", (long)sender.tag];
    self.statusDetailLabel.stringValue = @"The next extra mouse button will be assigned to this row.";
}

- (void)detectionTimedOut:(NSTimer *)timer {
    (void)timer;
    [self cancelDetection];
    [self refreshHealth];
}

- (void)cancelDetection {
    [self.detectTimer invalidate];
    self.detectTimer = nil;
    self.detectingSlot = 0;
    [self refreshInterface];
}

- (void)assignPhysicalButton:(NSInteger)buttonNumber toSlot:(NSInteger)slot {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *targetKey = slot == 1 ? MPButtonOneKey : MPButtonTwoKey;
    NSString *otherKey = slot == 1 ? MPButtonTwoKey : MPButtonOneKey;
    NSInteger oldTarget = [defaults integerForKey:targetKey];
    NSInteger otherButton = [defaults integerForKey:otherKey];
    [defaults setInteger:buttonNumber forKey:targetKey];
    if (buttonNumber == otherButton) [defaults setInteger:oldTarget forKey:otherKey];
    [self cancelDetection];
    [self refreshHealth];
}

- (void)requestAccessibility:(id)sender {
    (void)sender;
    NSDictionary *options = @{ (__bridge id)kAXTrustedCheckOptionPrompt: @YES };
    AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
    NSURL *url = [NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"];
    [[NSWorkspace sharedWorkspace] openURL:url];
    self.statusLabel.stringValue = @"Enable MousePilot in Accessibility";
    self.statusDetailLabel.stringValue = @"Return here after switching it on; detection starts automatically.";
}

- (NSString *)launchAgentPath {
    return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/LaunchAgents/local.codex.mousepilot.plist"];
}

- (BOOL)isLaunchAtLoginEnabled {
    return [[NSFileManager defaultManager] fileExistsAtPath:self.launchAgentPath];
}

- (void)toggleLogin:(NSSwitch *)sender {
    BOOL enable = sender.state == NSControlStateValueOn;
    NSFileManager *files = NSFileManager.defaultManager;
    NSString *path = self.launchAgentPath;
    NSError *error = nil;
    if (enable) {
        NSString *directory = [path stringByDeletingLastPathComponent];
        [files createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:&error];
        if (!error) {
            NSDictionary *plist = @{
                @"Label": MPBundleIdentifier,
                @"ProgramArguments": @[NSBundle.mainBundle.executablePath, @"--background"],
                @"RunAtLoad": @YES,
                @"KeepAlive": @NO,
                @"ProcessType": @"Interactive",
                @"LimitLoadToSessionType": @"Aqua",
            };
            if (![plist writeToFile:path atomically:YES]) {
                error = [NSError errorWithDomain:MPBundleIdentifier code:1 userInfo:@{NSLocalizedDescriptionKey: @"Could not write the login item."}];
            }
        }
    } else if ([files fileExistsAtPath:path]) {
        [files removeItemAtPath:path error:&error];
    }
    if (error) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"Couldn’t update Start at Login";
        alert.informativeText = error.localizedDescription;
        [alert beginSheetModalForWindow:self.window completionHandler:nil];
    }
    self.loginSwitch.state = [self isLaunchAtLoginEnabled] ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)refreshInterface {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    BOOL enabled = [defaults boolForKey:MPEnabledKey];
    NSInteger actionOne = [defaults integerForKey:MPActionOneKey];
    NSInteger actionTwo = [defaults integerForKey:MPActionTwoKey];
    self.enabledSwitch.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
    self.enabledMenuItem.state = enabled ? NSControlStateValueOn : NSControlStateValueOff;
    self.buttonOneLabel.stringValue = [NSString stringWithFormat:@"Button %ld", (long)[defaults integerForKey:MPButtonOneKey]];
    self.buttonTwoLabel.stringValue = [NSString stringWithFormat:@"Button %ld", (long)[defaults integerForKey:MPButtonTwoKey]];
    [self.actionOnePopup selectItemAtIndex:MAX(0, MIN(actionOne, (NSInteger)MPActionTitles().count - 1))];
    [self.actionTwoPopup selectItemAtIndex:MAX(0, MIN(actionTwo, (NSInteger)MPActionTitles().count - 1))];
    self.routeOne.active = actionOne != MPActionPassThrough;
    self.routeTwo.active = actionTwo != MPActionPassThrough;
    [self.routeOne setNeedsDisplay:YES];
    [self.routeTwo setNeedsDisplay:YES];
    self.detectOneButton.title = self.detectingSlot == 1 ? @"Press now…" : @"Detect…";
    self.detectTwoButton.title = self.detectingSlot == 2 ? @"Press now…" : @"Detect…";
    self.detectOneButton.enabled = self.detectingSlot != 2;
    self.detectTwoButton.enabled = self.detectingSlot != 1;
    self.loginSwitch.state = [self isLaunchAtLoginEnabled] ? NSControlStateValueOn : NSControlStateValueOff;
}

- (void)refreshHealth {
    BOOL enabled = [NSUserDefaults.standardUserDefaults boolForKey:MPEnabledKey];
    BOOL trusted = AXIsProcessTrusted();
    if (enabled && trusted) {
        [self startEventTap];
    } else {
        [self stopEventTap];
    }

    if (!enabled) {
        self.statusDot.layer.backgroundColor = MPColor(0xAAB8CA).CGColor;
        self.statusLabel.stringValue = @"MousePilot is paused";
        self.statusDetailLabel.stringValue = @"Your normal mouse behavior is unchanged.";
        self.statusMenuItem.title = @"Paused";
        self.permissionButton.hidden = trusted;
    } else if (!trusted) {
        self.statusDot.layer.backgroundColor = MPColor(0xF1A33C).CGColor;
        self.statusLabel.stringValue = @"Accessibility permission required";
        self.statusDetailLabel.stringValue = @"Permission is needed to read side buttons and send shortcuts.";
        self.statusMenuItem.title = @"Permission required";
        self.permissionButton.hidden = NO;
    } else if (self.eventTap) {
        self.statusDot.layer.backgroundColor = MPColor(0x2CCB7F).CGColor;
        if (!self.detectingSlot) {
            if (self.lastEventDate && -[self.lastEventDate timeIntervalSinceNow] < 4.0) {
                self.statusLabel.stringValue = self.lastEventSummary;
                self.statusDetailLabel.stringValue = @"Input received and the configured action was dispatched.";
            } else {
                self.statusLabel.stringValue = @"Mouse monitoring active";
                self.statusDetailLabel.stringValue = @"Button mappings are ready.";
            }
        }
        self.statusMenuItem.title = @"Monitoring active";
        self.permissionButton.hidden = YES;
    } else {
        self.statusDot.layer.backgroundColor = MPColor(0xE25050).CGColor;
        self.statusLabel.stringValue = @"Mouse monitor could not start";
        self.statusDetailLabel.stringValue = @"Turn MousePilot off and on, or relaunch the app.";
        self.statusMenuItem.title = @"Monitor unavailable";
        self.permissionButton.hidden = YES;
    }
    [self refreshInterface];
}

- (void)startEventTap {
    if (self.eventTap || !AXIsProcessTrusted()) return;
    CGEventMask mask = CGEventMaskBit(kCGEventOtherMouseDown) | CGEventMaskBit(kCGEventOtherMouseUp);
    self.eventTap = CGEventTapCreate(kCGSessionEventTap,
                                     kCGHeadInsertEventTap,
                                     kCGEventTapOptionDefault,
                                     mask,
                                     MPMouseEventCallback,
                                     (__bridge void *)self);
    if (!self.eventTap) {
        self.eventTapFailed = YES;
        return;
    }
    self.eventTapSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, self.eventTap, 0);
    CFRunLoopAddSource(CFRunLoopGetMain(), self.eventTapSource, kCFRunLoopCommonModes);
    CGEventTapEnable(self.eventTap, true);
    self.eventTapFailed = NO;
}

- (void)stopEventTap {
    if (self.eventTapSource) {
        CFRunLoopRemoveSource(CFRunLoopGetMain(), self.eventTapSource, kCFRunLoopCommonModes);
        CFRelease(self.eventTapSource);
        self.eventTapSource = NULL;
    }
    if (self.eventTap) {
        CFMachPortInvalidate(self.eventTap);
        CFRelease(self.eventTap);
        self.eventTap = NULL;
    }
}

- (void)performAction:(MPAction)action {
    MPShortcut shortcut = MPResolvedShortcutForAction(action);
    if (!shortcut.valid) return;
    CGEventRef keyDown = CGEventCreateKeyboardEvent(NULL, shortcut.keyCode, true);
    CGEventRef keyUp = CGEventCreateKeyboardEvent(NULL, shortcut.keyCode, false);
    if (!keyDown || !keyUp) {
        if (keyDown) CFRelease(keyDown);
        if (keyUp) CFRelease(keyUp);
        return;
    }
    CGEventFlags originalFlags = CGEventGetFlags(keyDown);
    CGEventSetFlags(keyDown, shortcut.flags);
    CGEventSetFlags(keyUp, originalFlags);
    CGEventPost(kCGSessionEventTap, keyDown);
    CGEventPost(kCGSessionEventTap, keyUp);
    CFRelease(keyDown);
    CFRelease(keyUp);
}

- (BOOL)handleMouseEventType:(CGEventType)type event:(CGEventRef)event {
    if (![NSUserDefaults.standardUserDefaults boolForKey:MPEnabledKey]) return NO;
    NSInteger physicalButton = CGEventGetIntegerValueField(event, kCGMouseEventButtonNumber) + 1;
    if (type == kCGEventOtherMouseDown && self.detectingSlot) {
        NSInteger slot = self.detectingSlot;
        dispatch_async(dispatch_get_main_queue(), ^{
            [self assignPhysicalButton:physicalButton toSlot:slot];
        });
        return YES;
    }

    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSInteger slot = MPSlotForPhysicalButton(physicalButton,
                                              [defaults integerForKey:MPButtonOneKey],
                                              [defaults integerForKey:MPButtonTwoKey]);
    if (!slot) {
        if (type == kCGEventOtherMouseDown) {
            dispatch_async(dispatch_get_main_queue(), ^{
                self.lastEventSummary = [NSString stringWithFormat:@"Button %ld received — not mapped", (long)physicalButton];
                self.lastEventDate = NSDate.date;
                [self refreshHealth];
            });
        }
        return NO;
    }
    MPAction action = (MPAction)[defaults integerForKey:(slot == 1 ? MPActionOneKey : MPActionTwoKey)];
    if (action == MPActionPassThrough) return NO;
    if (type == kCGEventOtherMouseDown) {
        NSString *summary = [NSString stringWithFormat:@"Button %ld received → %@", (long)physicalButton, MPActionTitles()[action]];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.lastEventSummary = summary;
            self.lastEventDate = NSDate.date;
            [self performAction:action];
            [self refreshHealth];
        });
    }
    return YES;
}

@end

static int MPRunSelfTests(void) {
    int failures = 0;
#define MP_ASSERT(condition, message) do { \
    if (!(condition)) { fprintf(stderr, "FAIL: %s\n", message); failures++; } \
    else { printf("PASS: %s\n", message); } \
} while (0)
    MP_ASSERT(MPActionTitles().count == 10, "all configurable actions are registered");
    MP_ASSERT(!MPShortcutForAction(MPActionPassThrough).valid, "pass-through does not synthesize a shortcut");
    MP_ASSERT(MPShortcutForAction(MPActionPreviousDesktop).keyCode == kVK_LeftArrow, "previous desktop uses Left Arrow");
    MP_ASSERT(MPShortcutForAction(MPActionPreviousDesktop).flags == kCGEventFlagMaskControl, "previous desktop uses Control");
    MP_ASSERT(MPShortcutForAction(MPActionNextDesktop).keyCode == kVK_RightArrow, "next desktop uses Right Arrow");
    MP_ASSERT(MPSlotForPhysicalButton(4, 4, 5) == 1, "default Button 4 maps to side button 1");
    MP_ASSERT(MPSlotForPhysicalButton(5, 4, 5) == 2, "default Button 5 maps to side button 2");
    MP_ASSERT(MPSlotForPhysicalButton(8, 4, 5) == 0, "unconfigured buttons remain untouched");
    MP_ASSERT(MPShortcutForAction(MPActionSwitchApp).flags == kCGEventFlagMaskCommand, "app switching uses an explicit Command modifier");
    MP_ASSERT(MPSymbolicHotKeyForAction(MPActionPreviousDesktop) == 79, "previous desktop uses the macOS symbolic hotkey");
    MP_ASSERT(MPSymbolicHotKeyForAction(MPActionNextDesktop) == 81, "next desktop uses the macOS symbolic hotkey");
    MP_ASSERT((MPResolvedShortcutForAction(MPActionPreviousDesktop).flags & kCGEventFlagMaskSecondaryFn) != 0, "desktop fallback includes the Function modifier");
    printf("MousePilot self-test: %s\n", failures ? "FAILED" : "PASSED");
    return failures ? 1 : 0;
#undef MP_ASSERT
}

static int MPPrintDiagnostics(void) {
    MPRegisterDefaults();
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    printf("MousePilot diagnostics\n");
    printf("bundle=%s\n", NSBundle.mainBundle.bundlePath.UTF8String);
    printf("version=%s\n", [[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] UTF8String]);
    printf("architecture=%s\n", [NSProcessInfo.processInfo.operatingSystemVersionString UTF8String]);
    printf("accessibility=%s\n", AXIsProcessTrusted() ? "trusted" : "not-trusted");
    printf("enabled=%s\n", [defaults boolForKey:MPEnabledKey] ? "yes" : "no");
    printf("button1=%ld action1=%s\n", (long)[defaults integerForKey:MPButtonOneKey], MPActionTitles()[[defaults integerForKey:MPActionOneKey]].UTF8String);
    printf("button2=%ld action2=%s\n", (long)[defaults integerForKey:MPButtonTwoKey], MPActionTitles()[[defaults integerForKey:MPActionTwoKey]].UTF8String);
    return 0;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSArray<NSString *> *arguments = NSProcessInfo.processInfo.arguments;
        if ([arguments containsObject:@"--self-test"]) return MPRunSelfTests();
        if ([arguments containsObject:@"--diagnostics"]) return MPPrintDiagnostics();
        NSApplication *application = NSApplication.sharedApplication;
        MPAppController *controller = [[MPAppController alloc] init];
        application.delegate = controller;
        return NSApplicationMain(argc, argv);
    }
}
