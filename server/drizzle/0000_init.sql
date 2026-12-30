CREATE TABLE `assets` (
	`user_id` text NOT NULL,
	`asset_id` text NOT NULL,
	`r2_key` text NOT NULL,
	`kind` text NOT NULL,
	`content_type` text NOT NULL,
	`size_bytes` integer NOT NULL,
	`referenced_at` integer,
	`deleted_at` integer,
	`created_at` integer NOT NULL,
	PRIMARY KEY(`user_id`, `asset_id`),
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX `assets_cleanup_idx` ON `assets` (`deleted_at`,`created_at`);--> statement-breakpoint
CREATE INDEX `assets_unreferenced_idx` ON `assets` (`referenced_at`,`created_at`);--> statement-breakpoint
CREATE TABLE `auth_accounts` (
	`id` text PRIMARY KEY NOT NULL,
	`user_id` text NOT NULL,
	`provider` text NOT NULL,
	`provider_account_id` text NOT NULL,
	`email` text,
	`created_at` integer NOT NULL,
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE UNIQUE INDEX `auth_accounts_provider_sub_idx` ON `auth_accounts` (`provider`,`provider_account_id`);--> statement-breakpoint
CREATE INDEX `auth_accounts_user_idx` ON `auth_accounts` (`user_id`);--> statement-breakpoint
CREATE TABLE `devices` (
	`id` text NOT NULL,
	`user_id` text NOT NULL,
	`name` text NOT NULL,
	`platform` text NOT NULL,
	`app_version` text,
	`last_synced_seq` integer DEFAULT 0 NOT NULL,
	`last_seen_at` integer NOT NULL,
	`revoked_at` integer,
	`created_at` integer NOT NULL,
	PRIMARY KEY(`user_id`, `id`),
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX `devices_user_idx` ON `devices` (`user_id`);--> statement-breakpoint
CREATE TABLE `poems` (
	`user_id` text NOT NULL,
	`sync_id` text NOT NULL,
	`title` text DEFAULT '' NOT NULL,
	`poem` text DEFAULT '' NOT NULL,
	`poem_rich_json` text NOT NULL,
	`created_at` integer,
	`last_edit` integer,
	`deleted_at` integer,
	`is_hard_deleted` integer DEFAULT false NOT NULL,
	`content_hash` text NOT NULL,
	`version` integer DEFAULT 1 NOT NULL,
	`sync_seq` integer NOT NULL,
	`updated_at` integer NOT NULL,
	`updated_by_device_id` text,
	PRIMARY KEY(`user_id`, `sync_id`),
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX `poems_user_seq_idx` ON `poems` (`user_id`,`sync_seq`);--> statement-breakpoint
CREATE INDEX `poems_tombstone_cleanup_idx` ON `poems` (`is_hard_deleted`,`updated_at`);--> statement-breakpoint
CREATE TABLE `sessions` (
	`id` text PRIMARY KEY NOT NULL,
	`user_id` text NOT NULL,
	`device_id` text NOT NULL,
	`refresh_token_hash` text NOT NULL,
	`expires_at` integer NOT NULL,
	`revoked_at` integer,
	`created_at` integer NOT NULL,
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade,
	FOREIGN KEY (`user_id`,`device_id`) REFERENCES `devices`(`user_id`,`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE UNIQUE INDEX `sessions_refresh_token_hash_unique` ON `sessions` (`refresh_token_hash`);--> statement-breakpoint
CREATE INDEX `sessions_user_device_idx` ON `sessions` (`user_id`,`device_id`);--> statement-breakpoint
CREATE INDEX `sessions_expires_at_idx` ON `sessions` (`expires_at`);--> statement-breakpoint
CREATE TABLE `templates` (
	`user_id` text NOT NULL,
	`sync_id` text NOT NULL,
	`name` text NOT NULL,
	`data_json` text NOT NULL,
	`is_default` integer DEFAULT false NOT NULL,
	`deleted_at` integer,
	`content_hash` text NOT NULL,
	`version` integer DEFAULT 1 NOT NULL,
	`sync_seq` integer NOT NULL,
	`updated_at` integer NOT NULL,
	`updated_by_device_id` text,
	PRIMARY KEY(`user_id`, `sync_id`),
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE INDEX `templates_user_seq_idx` ON `templates` (`user_id`,`sync_seq`);--> statement-breakpoint
CREATE INDEX `templates_tombstone_cleanup_idx` ON `templates` (`deleted_at`,`updated_at`);--> statement-breakpoint
CREATE TABLE `user_prefs` (
	`user_id` text PRIMARY KEY NOT NULL,
	`name` text,
	`profile_asset_id` text,
	`theme` text DEFAULT 'System Default' NOT NULL,
	`accent_color` integer,
	`content_hash` text NOT NULL,
	`version` integer DEFAULT 1 NOT NULL,
	`sync_seq` integer NOT NULL,
	`updated_at` integer NOT NULL,
	`updated_by_device_id` text,
	FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON UPDATE no action ON DELETE cascade
);
--> statement-breakpoint
CREATE TABLE `users` (
	`id` text PRIMARY KEY NOT NULL,
	`primary_email` text NOT NULL,
	`display_name` text,
	`avatar_url` text,
	`sync_seq` integer DEFAULT 0 NOT NULL,
	`tombstones_purged_before_seq` integer DEFAULT 0 NOT NULL,
	`tombstones_purged_at` integer,
	`cloud_sync_enabled` integer DEFAULT false NOT NULL,
	`drive_backup_enabled` integer DEFAULT false NOT NULL,
	`backup_device_id` text,
	`created_at` integer NOT NULL,
	`updated_at` integer NOT NULL
);
