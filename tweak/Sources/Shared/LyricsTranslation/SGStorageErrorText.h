// The translation store reports its errors in English. This words them in the app language where they are shown;
// a message that is not listed, such as one from the system, stays as it is.
#import "Core/SGLocalize.h"

static inline NSString *SGStorageErrorText(NSString *message) {
    if (!message) return message;
    NSDictionary<NSString *, NSString *> *texts = @{
        @"Invalid translation record.":
            SGL(@"settings.translation.error.invalid_record", @"Invalid translation record."),
        @"Saved record changed while reading. Try again.":
            SGL(@"settings.translation.error.record_changed", @"Saved record changed while reading. Try again."),
        @"Translation write was cancelled.":
            SGL(@"settings.translation.error.write_cancelled", @"Translation write was cancelled."),
        @"No generated translations to save.":
            SGL(@"settings.translation.error.no_generated", @"No generated translations to save."),
        @"Invalid AI record identity.":
            SGL(@"settings.translation.error.invalid_identity", @"Invalid AI record identity."),
        @"Import preview is no longer available.":
            SGL(@"settings.translation.error.preview_gone", @"Import preview is no longer available."),
        @"Invalid or unsupported translation archive.":
            SGL(@"settings.translation.error.invalid_archive", @"Invalid or unsupported translation archive."),
        @"Could not write export.":
            SGL(@"settings.translation.error.export_write", @"Could not write export."),
        @"Could not flush export.":
            SGL(@"settings.translation.error.export_flush", @"Could not flush export."),
        @"Expanded translation archive exceeds 256 MiB.":
            SGL(@"settings.translation.error.too_large", @"Expanded translation archive exceeds 256 MiB."),
        @"Invalid translation import metadata.":
            SGL(@"settings.translation.error.invalid_metadata", @"Invalid translation import metadata."),
        @"Translation write verification failed.":
            SGL(@"settings.translation.error.write_verify", @"Translation write verification failed."),
        @"Invalid legacy translation.":
            SGL(@"settings.translation.error.invalid_legacy", @"Invalid legacy translation."),
        @"Migration verification failed.":
            SGL(@"settings.translation.error.migration_verify", @"Migration verification failed."),
        @"Resume the interrupted import before starting another.":
            SGL(@"settings.translation.error.import_resume", @"Resume the interrupted import before starting another."),
        @"Could not determine translation filesystem naming rules.":
            SGL(@"settings.translation.error.naming_rules", @"Could not determine translation filesystem naming rules."),
        @"Import interrupted; committed records were kept.":
            SGL(@"settings.translation.error.import_interrupted", @"Import interrupted; committed records were kept."),
        @"Invalid archive; no saved records were changed.":
            SGL(@"settings.translation.error.archive_unchanged", @"Invalid archive; no saved records were changed."),
        @"Invalid or oversized JSON.":
            SGL(@"settings.translation.error.json_oversized", @"Invalid or oversized JSON."),
        @"Invalid JSON or duplicate keys.":
            SGL(@"settings.translation.error.json_invalid", @"Invalid JSON or duplicate keys."),
        @"Translation directory is not a directory.":
            SGL(@"settings.translation.error.not_directory", @"Translation directory is not a directory."),
        @"Storage unavailable before unlock.":
            SGL(@"settings.translation.error.locked", @"Storage unavailable before unlock."),
        @"Translation storage is unavailable.":
            SGL(@"settings.translation.error.unavailable", @"Translation storage is unavailable."),
        @"Translation migration metadata is unreadable; nothing was reset.":
            SGL(@"settings.translation.error.migration_metadata", @"Translation migration metadata is unreadable; nothing was reset."),
        @"Invalid deletion authority.":
            SGL(@"settings.translation.error.deletion_authority", @"Invalid deletion authority."),
        @"Import has no durable write authority.":
            SGL(@"settings.translation.error.write_authority", @"Import has no durable write authority."),
        @"Invalid translation descriptor.":
            SGL(@"settings.translation.error.descriptor", @"Invalid translation descriptor."),
        @"Invalid translation identity.":
            SGL(@"settings.translation.error.identity", @"Invalid translation identity."),
        @"Invalid or oversized translation file.":
            SGL(@"settings.translation.error.file_oversized", @"Invalid or oversized translation file."),
        @"Invalid translation filename.":
            SGL(@"settings.translation.error.filename", @"Invalid translation filename."),
        @"Storage ceiling reached; export or delete records before adding data.":
            SGL(@"settings.translation.error.ceiling", @"Storage ceiling reached; export or delete records before adding data."),
        @"Insufficient free space to save translations safely.":
            SGL(@"settings.translation.error.free_space", @"Insufficient free space to save translations safely."),
        @"Invalid translation map.":
            SGL(@"settings.translation.error.map", @"Invalid translation map."),
        @"Invalid recovery record.":
            SGL(@"settings.translation.error.recovery", @"Invalid recovery record."),
        @"Merged translation exceeds the record limit.":
            SGL(@"settings.translation.error.merged_limit", @"Merged translation exceeds the record limit."),
        @"Invalid legacy cache directory.":
            SGL(@"settings.translation.error.legacy_directory", @"Invalid legacy cache directory."),
        @"Missing legacy translation filename.":
            SGL(@"settings.translation.error.legacy_filename", @"Missing legacy translation filename."),
        @"Legacy migration is incomplete. Original files remain available.":
            SGL(@"settings.translation.error.legacy_incomplete", @"Legacy migration is incomplete. Original files remain available."),
        @"Invalid deletion identity.":
            SGL(@"settings.translation.error.deletion_identity", @"Invalid deletion identity."),
        @"Invalid translation cache directory.":
            SGL(@"settings.translation.error.cache_directory", @"Invalid translation cache directory."),
        @"Invalid translation namespace directory.":
            SGL(@"settings.translation.error.namespace_directory", @"Invalid translation namespace directory."),
        @"Export failed.":
            SGL(@"settings.translation.error.export_failed", @"Export failed."),
        @"Invalid saved record.":
            SGL(@"settings.translation.error.saved_record", @"Invalid saved record."),
        @"Unexpected item in translation storage.":
            SGL(@"settings.translation.error.unexpected_item", @"Unexpected item in translation storage."),
    };
    // A full export names its folder and the cause inside the sentence.
    NSString *prefix = @"Full export could not read all records in ";
    if ([message hasPrefix:prefix]) {
        NSString *rest = [message substringFromIndex:prefix.length];
        NSRange split = [rest rangeOfString:@": "];
        if (split.location != NSNotFound)
            return [NSString stringWithFormat:SGL(@"settings.translation.error.full_export", @"Full export could not read all records in %@: %@"),
                    [rest substringToIndex:split.location], SGStorageErrorText([rest substringFromIndex:NSMaxRange(split)])];
    }
    return texts[message] ?: message;
}
