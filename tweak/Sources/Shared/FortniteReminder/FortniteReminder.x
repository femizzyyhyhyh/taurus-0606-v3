#import <Foundation/Foundation.h>
#import <UserNotifications/UserNotifications.h>

// The OUT OF TIME event has ended. Keep this small cleanup hook for one release
// so notifications already scheduled by older Taurus builds are removed.
%ctor {
    @autoreleasepool {
        UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
        [center removePendingNotificationRequestsWithIdentifiers:@[@"SGRFortniteEventReminder"]];
        [center removeDeliveredNotificationsWithIdentifiers:@[@"SGRFortniteEventReminder"]];
    }
}
