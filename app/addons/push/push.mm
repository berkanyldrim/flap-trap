// Notices from the server, on the iPhone. plugin.gd puts this into dummy.cpp of the Xcode project.
// The game and this code talk through files in Documents, which is user://: push.gd leaves push_ask,
// this answers with push_token, and with push_room when a notice is tapped.
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#import <objc/runtime.h>
#include <fcntl.h>

static NSString *push_path(NSString *file) {
	return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:file];
}

static void push_write(NSString *file, NSString *text) {
	[text writeToFile:push_path(file) atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

static void push_register() {
	[UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
		dispatch_async(dispatch_get_main_queue(), ^{
			if (settings.authorizationStatus == UNAuthorizationStatusAuthorized) {
				[UIApplication.sharedApplication registerForRemoteNotifications];
			} else {
				[NSFileManager.defaultManager removeItemAtPath:push_path(@"push_token") error:nil];
			}
		});
	}];
}

static void push_got_token(id self, SEL selector, UIApplication *app, NSData *token) {
	NSMutableString *hex = [NSMutableString string];
	const unsigned char *bytes = (const unsigned char *)token.bytes;
	for (NSUInteger i = 0; i < token.length; i++) {
		[hex appendFormat:@"%02x", bytes[i]];
	}
	push_write(@"push_token", hex);
}

static void push_no_token(id self, SEL selector, UIApplication *app, NSError *error) {
	NSLog(@"Push: %@", error);
}

@interface FlapTrapNotices : NSObject <UNUserNotificationCenterDelegate>
@end

@implementation FlapTrapNotices
- (void)userNotificationCenter:(UNUserNotificationCenter *)center didReceiveNotificationResponse:(UNNotificationResponse *)response withCompletionHandler:(void (^)(void))done {
	NSString *room = response.notification.request.content.userInfo[@"room"];
	if ([room isKindOfClass:NSString.class]) {
		push_write(@"push_room", room);
	}
	done();
}
@end

// iOS shows the question once, later it only repeats the answer.
static void push_look_for_ask() {
	if (![NSFileManager.defaultManager removeItemAtPath:push_path(@"push_ask") error:nil]) {
		return;
	}
	[UNUserNotificationCenter.currentNotificationCenter requestAuthorizationWithOptions:(UNAuthorizationOptionAlert | UNAuthorizationOptionSound) completionHandler:^(BOOL granted, NSError *error) {
		push_register();
	}];
}

// Runs before the app starts: iOS looks up what the delegate can do only once.
__attribute__((constructor)) static void push_begin() {
	Class app = NSClassFromString(@"GDTApplicationDelegate");
	if (app == nil) {
		NSLog(@"Push: Godot's application delegate has another name now");
		return;
	}
	class_addMethod(app, @selector(application:didRegisterForRemoteNotificationsWithDeviceToken:), (IMP)push_got_token, "v@:@@");
	class_addMethod(app, @selector(application:didFailToRegisterForRemoteNotificationsWithError:), (IMP)push_no_token, "v@:@@");
	[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil queue:nil usingBlock:^(NSNotification *event) {
		static FlapTrapNotices *notices = [[FlapTrapNotices alloc] init];
		UNUserNotificationCenter.currentNotificationCenter.delegate = notices;
	}];
	[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *event) {
		static dispatch_source_t watch = nil;
		if (watch == nil) {
			int folder = open(push_path(@"").fileSystemRepresentation, O_EVTONLY);
			if (folder >= 0) {
				watch = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, folder, DISPATCH_VNODE_WRITE, dispatch_get_main_queue());
				dispatch_source_set_event_handler(watch, ^{
					push_look_for_ask();
				});
				dispatch_resume(watch);
			}
		}
		[UNUserNotificationCenter.currentNotificationCenter removeAllDeliveredNotifications];
		push_look_for_ask();
		push_register();
	}];
}
