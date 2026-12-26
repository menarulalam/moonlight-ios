// Inject contacts into the real handler without starting a streaming session.
// Compiled only for simulator debug builds and activated by a launch argument.
static BOOL recording;
static int downs, ups, heldKey;
static int recordButton(char action, int button) {
    if (!recording) return LiSendMouseButtonEvent(action,button);
    if (action == BUTTON_ACTION_PRESS) downs++; else ups++;
    return 0;
}
static int recordKey(short key, char action, char flags) {
    if (!recording) return LiSendKeyboardEvent(key,action,flags);
    heldKey = action == KEY_ACTION_DOWN ? (key & 255) : 0;
    return 0;
}
#define LiSendMouseButtonEvent recordButton
#define LiSendKeyboardEvent recordKey
@interface DuoContact : NSObject
@property CGPoint point;
@end
@implementation DuoContact
- (UITouchType)type { return UITouchTypeDirect; }
- (CGPoint)locationInView:(UIView *)v { return self.point; }
@end
@interface DuoView : StreamView
@property CGPoint sent;
@end
@implementation DuoView
- (CGSize)getVideoAreaSize { return CGSizeMake(960,540); }
- (void)updateCursorLocation:(CGPoint)p isMouse:(BOOL)m { self.sent = p; }
@end
void runDuoTests(void) {
    recording = YES;
    DuoView *v = [[DuoView alloc] initWithFrame:CGRectMake(0,0,960,800)];
    AbsoluteTouchHandler *h = [[AbsoluteTouchHandler alloc] initWithView:v];
    DuoContact *a = [DuoContact new], *b = [DuoContact new];
    NSSet *one = [NSSet setWithObject:a], *two = [NSSet setWithObjects:a,b,nil];
    UIEvent *event = (id)[NSObject new];
    a.point = CGPointMake(400,50);
    [h touchesBegan:one withEvent:event];
    NSCAssert(!downs,@"letterbox press");
    a.point = CGPointMake(400,400);
    [h touchesBegan:one withEvent:event];
    a.point = CGPointMake(430,400);
    [h touchesMoved:one withEvent:event];
    NSCAssert(downs == 1 && v.sent.x == 430,@"drag");
    b.point = CGPointMake(530,400);
    [h touchesBegan:[NSSet setWithObject:b] withEvent:event];
    a.point = CGPointMake(380,400); b.point = CGPointMake(580,400);
    [h touchesMoved:two withEvent:event];
    NSCAssert(heldKey == 0x7D && v.sent.y == 130,@"pinch");
    [h touchesEnded:one withEvent:event];
    NSCAssert(ups == 1 && !heldKey,@"partial lift");
    [h touchesEnded:[NSSet setWithObject:b] withEvent:event];
    [h touchesBegan:two withEvent:event];
    a.point = CGPointMake(400,420); b.point = CGPointMake(600,420);
    [h touchesMoved:two withEvent:event];
    NSCAssert(heldKey == 0x7C && v.sent.x == 500 && v.sent.y == 420,@"pan");
    [h cancelDuoGesture];
    NSCAssert(!heldKey && downs == 2 && ups == 2,@"resize cancel");
    recording = NO;
    [@"passed" writeToFile:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/duo-test"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

