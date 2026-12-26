//
//  AbsoluteTouchHandler.m
//  Moonlight
//
//  Created by Cameron Gutman on 11/1/20.
//  Copyright © 2020 Moonlight Game Streaming Project. All rights reserved.
//

#import "AbsoluteTouchHandler.h"

#include <Limelight.h>

// How long the fingers must be stationary to start a right click
#define LONG_PRESS_ACTIVATION_DELAY 0.650f

// How far the finger can move before it cancels a right click
#define LONG_PRESS_ACTIVATION_DELTA 0.01f

// How long the double tap deadzone stays in effect between touch up and touch down
#define DOUBLE_TAP_DEAD_ZONE_DELAY 0.250f

// How far the finger can move before it can override the double tap deadzone
#define DOUBLE_TAP_DEAD_ZONE_DELTA 0.025f

#if DEBUG && TARGET_OS_SIMULATOR && !TARGET_OS_TV
#include "../../Tests/DuoTests.inc"
#endif

@implementation AbsoluteTouchHandler {
    __weak StreamView* view;
    
    BOOL duo, pressed, suspended;
    NSMutableArray<UITouch *> *contacts;
    CGPoint anchor, initialCenter;
    CGFloat initialSpan;
    short modifier;
    NSTimer* longPressTimer;
    UITouch* lastTouchDown;
    CGPoint lastTouchDownLocation;
    UITouch* lastTouchUp;
    CGPoint lastTouchUpLocation;
}

- (id)initWithView:(StreamView*)view {
    self = [self init];
    self->view = view;
    duo = ![[NSUserDefaults standardUserDefaults] boolForKey:@"classicTouch"];
    contacts = [NSMutableArray array];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(resign:)
        name:UIApplicationWillResignActiveNotification object:nil];
    return self;
}

- (void)resign:(NSNotification *)notification { [self cancelDuoGesture]; }

- (void)cancelDuoGesture {
    if (pressed) LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
    if (modifier) LiSendKeyboardEvent(modifier, KEY_ACTION_UP, 0);
    pressed = NO;
    modifier = 0;
    suspended = NO;
    [contacts removeAllObjects];
}

- (void)duoDown:(NSSet *)touches {
    if (suspended || modifier) return;
    CGSize s = view.getVideoAreaSize;
    CGRect region = CGRectMake(CGRectGetMidX(view.bounds)-s.width/2,
                               CGRectGetMidY(view.bounds)-s.height/2,s.width,s.height);
    for (UITouch *t in touches) {
        if (t.type == UITouchTypeDirect && CGRectContainsPoint(region,[t locationInView:view]))
            [contacts addObject:t];
    }
    if (contacts.count > 2) { [self cancelDuoGesture]; return; }
    if (!contacts.count) return;
    if (!pressed && contacts.count == 1) {
        anchor = [contacts.firstObject locationInView:view];
        [view updateCursorLocation:anchor isMouse:NO];
        LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
        pressed = YES;
    } else if (contacts.count == 2) {
        CGPoint a = [contacts[0] locationInView:view], b = [contacts[1] locationInView:view];
        initialCenter = CGPointMake((a.x+b.x)/2,(a.y+b.y)/2);
        initialSpan = MAX(1,hypot(a.x-b.x,a.y-b.y));
        if (!pressed) anchor = initialCenter;
    }
}

- (void)duoMove {
    if (suspended || !contacts.count) return;
    CGPoint a = [contacts[0] locationInView:view];
    if (contacts.count == 1) {
        anchor = a;
        [view updateCursorLocation:a isMouse:NO];
        return;
    }
    CGPoint b = [contacts[1] locationInView:view];
    CGFloat dx = (a.x+b.x)/2-initialCenter.x, dy = (a.y+b.y)/2-initialCenter.y;
    CGFloat span = MAX(1,hypot(a.x-b.x,a.y-b.y));
    if (!modifier) {
        CGFloat pan = hypot(dx,dy), pinch = fabs(span-initialSpan);
        if (MAX(pan,pinch) < 6) return;
        // F13 and F14 are momentary camera overrides in the host plugin.
        modifier = pinch > pan ? (short)0x807D : (short)0x807C;
        LiSendKeyboardEvent(modifier, KEY_ACTION_DOWN, 0);
        if (!pressed) {
            [view updateCursorLocation:anchor isMouse:NO];
            LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
            pressed = YES;
        }
    }
    CGPoint p = modifier == (short)0x807D ?
        CGPointMake(anchor.x,anchor.y - 0.5*view.getVideoAreaSize.height*log2(span/initialSpan)) :
        CGPointMake(anchor.x+dx,anchor.y+dy);
    [view updateCursorLocation:p isMouse:NO];
}

- (void)onLongPressStart:(NSTimer*)timer {
    // Raise the left click and start a right click
    LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);
    LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_RIGHT);
}

- (void)touchesBegan:(NSSet *)touches withEvent:(UIEvent *)event {
    if (duo) {
        if (event.allTouches.count >= 3) { [self cancelDuoGesture]; return; }
        [self duoDown:touches];
        return;
    }
    // Ignore touch down events with more than one finger
    if ([[event allTouches] count] > 1) {
        return;
    }
    
    UITouch* touch = [touches anyObject];
    CGPoint touchLocation = [touch locationInView:view];
    
    // Don't reposition for finger down events within the deadzone. This makes double-clicking easier.
    if (touch.timestamp - lastTouchUp.timestamp > DOUBLE_TAP_DEAD_ZONE_DELAY ||
        sqrt(pow((touchLocation.x / view.bounds.size.width) - (lastTouchUpLocation.x / view.bounds.size.width), 2) +
             pow((touchLocation.y / view.bounds.size.height) - (lastTouchUpLocation.y / view.bounds.size.height), 2)) > DOUBLE_TAP_DEAD_ZONE_DELTA) {
        [view updateCursorLocation:touchLocation isMouse:NO];
    }
    
    // Press the left button down
    LiSendMouseButtonEvent(BUTTON_ACTION_PRESS, BUTTON_LEFT);
    
    // Start the long press timer
    longPressTimer = [NSTimer scheduledTimerWithTimeInterval:LONG_PRESS_ACTIVATION_DELAY
                                                      target:self
                                                    selector:@selector(onLongPressStart:)
                                                    userInfo:nil
                                                     repeats:NO];
    
    lastTouchDown = touch;
    lastTouchDownLocation = touchLocation;
}

- (void)touchesMoved:(NSSet *)touches withEvent:(UIEvent *)event {
    if (duo) { [self duoMove]; return; }
    // Ignore touch move events with more than one finger
    if ([[event allTouches] count] > 1) {
        return;
    }
    
    UITouch* touch = [touches anyObject];
    CGPoint touchLocation = [touch locationInView:view];
    
    if (sqrt(pow((touchLocation.x / view.bounds.size.width) - (lastTouchDownLocation.x / view.bounds.size.width), 2) +
             pow((touchLocation.y / view.bounds.size.height) - (lastTouchDownLocation.y / view.bounds.size.height), 2)) > LONG_PRESS_ACTIVATION_DELTA) {
        // Moved too far since touch down. Cancel the long press timer.
        [longPressTimer invalidate];
        longPressTimer = nil;
    }
    
    [view updateCursorLocation:[[touches anyObject] locationInView:view] isMouse:NO];
}

- (void)touchesEnded:(NSSet *)touches withEvent:(UIEvent *)event {
    if (duo) { if (![touches intersectsSet:[NSSet setWithArray:contacts]]) return;
        [contacts removeObjectsInArray:touches.allObjects];
        NSArray *remaining = contacts.copy;
        [self cancelDuoGesture];
        [contacts addObjectsFromArray:remaining];
        suspended = contacts.count > 0; return; }
    // Only fire this logic if all touches have ended
    if ([[event allTouches] count] == [touches count]) {
        // Cancel the long press timer
        [longPressTimer invalidate];
        longPressTimer = nil;

        // Left button up on finger up
        LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_LEFT);

        // Raise right button too in case we triggered a long press gesture
        LiSendMouseButtonEvent(BUTTON_ACTION_RELEASE, BUTTON_RIGHT);
        
        // Remember this last touch for touch-down deadzoning
        lastTouchUp = [touches anyObject];
        lastTouchUpLocation = [lastTouchUp locationInView:view];
    }
}

- (void)touchesCancelled:(NSSet *)touches withEvent:(UIEvent *)event {
    if (duo) { [self cancelDuoGesture]; return; }
    // Treat this as a normal touchesEnded event
    [self touchesEnded:touches withEvent:event];
}

@end
