CREATE TABLE IF NOT EXISTS `boss_transactions` (
    `id` int(11) NOT NULL AUTO_INCREMENT,
    `job_name` varchar(50) NOT NULL,
    `player_identifier` varchar(100) NOT NULL,
    `player_name` varchar(100) NOT NULL,
    `action` varchar(50) NOT NULL,
    `amount` int(11) NOT NULL DEFAULT 0,
    `reason` varchar(255) DEFAULT NULL,
    `date` timestamp NOT NULL DEFAULT current_timestamp(),
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `boss_emergency_codes` (
    `id` int(11) NOT NULL AUTO_INCREMENT,
    `job_name` varchar(50) NOT NULL,
    `current_code` varchar(50) NOT NULL DEFAULT 'zielony',
    `updated_by` varchar(100) DEFAULT NULL,
    `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
    PRIMARY KEY (`id`),
    UNIQUE KEY `unique_job` (`job_name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `boss_bodycam` (
    `id` int(11) NOT NULL AUTO_INCREMENT,
    `job_name` varchar(50) NOT NULL,
    `player_identifier` varchar(100) NOT NULL,
    `player_name` varchar(100) NOT NULL,
    `is_active` tinyint(1) NOT NULL DEFAULT 0,
    `started_at` timestamp NULL DEFAULT NULL,
    `stopped_at` timestamp NULL DEFAULT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `boss_bodycam_logs` (
    `id` int(11) NOT NULL AUTO_INCREMENT,
    `job_name` varchar(50) NOT NULL,
    `player_identifier` varchar(100) NOT NULL,
    `player_name` varchar(100) NOT NULL,
    `action` varchar(50) NOT NULL,
    `details` text DEFAULT NULL,
    `date` timestamp NOT NULL DEFAULT current_timestamp(),
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO `boss_emergency_codes` (`job_name`, `current_code`) VALUES 
    ('police', 'zielony'),
    ('ambulance', 'zielony'),
    ('mechanic', 'zielony')
ON DUPLICATE KEY UPDATE `current_code` = VALUES(`current_code`);