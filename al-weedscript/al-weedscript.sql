-- ================================================
-- al-weedscript Database Setup
-- Run this SQL in your database before starting the resource
-- ================================================

-- Society/shop balance table
CREATE TABLE IF NOT EXISTS `weed_society` (
    `id`    INT          NOT NULL AUTO_INCREMENT,
    `money` BIGINT       NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Insert a default row if none exists
INSERT INTO `weed_society` (`money`)
SELECT 0 WHERE NOT EXISTS (SELECT 1 FROM `weed_society`);

-- Storage (weed leaf count that workers deposit)
CREATE TABLE IF NOT EXISTS `weed_storage` (
    `id`    INT NOT NULL AUTO_INCREMENT,
    `boxes` INT NOT NULL DEFAULT 0,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO `weed_storage` (`boxes`)
SELECT 0 WHERE NOT EXISTS (SELECT 1 FROM `weed_storage`);

-- ================================================
-- ESX Items — add these to your `items` table
-- (Skip any that already exist)
-- ================================================

INSERT IGNORE INTO `items` (`name`, `label`, `weight`, `rare`, `can_remove`) VALUES
('bagged_weed',     'Weed',            100, 0, 1),
('2csbagged_weed',  '2Cs Pack',        100, 0, 1),
('clobagged_weed',  'Clover Pack',     100, 0, 1),
('bxbagged_weed',   'Braxtons Pack',   100, 0, 1),
('hobbagged_weed',  'HOB Pack',        100, 0, 1),
('6mobbagged_weed', '6 Mob Pack',      100, 0, 1),
('11sbagged_weed',  '11 Hatz Pack',    100, 0, 1),
('weed_edible',     'Brownie Edible',   50, 0, 1),
('gummy_edible',    'Gummy Edible',     50, 0, 1),
('rollingpaper',    'Rolling Paper',    10, 0, 1),
('lighter',         'Lighter',          10, 0, 1),
('joint',           'Joint',            10, 0, 1);

-- ================================================
-- ESX Job — add the weed job if it doesn't exist
-- ================================================

INSERT IGNORE INTO `jobs` (`name`, `label`) VALUES ('weed', 'Weed Shop');

INSERT IGNORE INTO `job_grades` (`job_name`, `grade`, `name`, `label`, `salary`, `skin_male`, `skin_female`) VALUES
('weed', 0, 'employee',          'Employee',          50,  '{}', '{}'),
('weed', 1, 'senior_employee',   'Senior Employee',   75,  '{}', '{}'),
('weed', 2, 'team_lead',         'Team Lead',         100, '{}', '{}'),
('weed', 3, 'assistant_manager', 'Assistant Manager', 150, '{}', '{}'),
('weed', 4, 'manager',           'Manager',           200, '{}', '{}'),
('weed', 5, 'boss',              'Boss',              300, '{}', '{}');