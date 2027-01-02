static void checkDiscoverBackup(NSUserDefaults *store) {
    NSString *track = @"spotify:track:0123456789abcdefghijkl";
    NSDictionary *settings = @{SGRKeyDiscover: @YES, SGRKeyDiscoverRuns: @NO,
                               SGRKeyDiscoverDropped: @[track, @"spotify:artist:0123456789abcdefghijkl"]};
    NSMutableDictionary *withHistory = [settings mutableCopy];
    withHistory[SGRKeyDiscoverSeen] = @[track];
    NSDictionary *backup = exportSettings(withHistory);
    HARNESS_CHECK([backup isEqual:settings]);
    HARNESS_CHECK((!exportSettings(@{SGRKeyDiscover: @2, SGRKeyDiscoverRuns: @"true",
                                     SGRKeyDiscoverDropped: @[@"spotify:album:0123456789abcdefghijkl"]}).count));
    importSettings(backup, store, @{});
    for (NSString *key in settings) HARNESS_CHECK([[store objectForKey:key] isEqual:settings[key]]);
    [store setObject:@[track] forKey:SGRKeyDiscoverSeen];
}

static void checkDiscoverReset(NSUserDefaults *store) {
    for (NSString *key in @[SGRKeyDiscover, SGRKeyDiscoverRuns, SGRKeyDiscoverDropped, SGRKeyDiscoverSeen])
        HARNESS_CHECK(![store objectForKey:key]);
}
