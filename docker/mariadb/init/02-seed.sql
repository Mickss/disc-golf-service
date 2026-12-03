-- Local dev only: fake test data. Runs automatically on a fresh DB (after 01-prod-schema.sql) and on demand via
-- scripts/seed-local.sh, which wipes all app data first. Never run this against prod.
-- Accounts (local passwords only): admin@example.test / admin123 (ADMIN),
-- player1..3@example.test / player123 (PLAYER).
-- Dates are relative to today so every registration status (OPEN, CLOSED, PASSED, ARCHIVED) stays visible.

USE disc_golf;

DELETE FROM user_event;
DELETE FROM password_reset_tokens;
DELETE FROM events;
DELETE FROM users;

-- jBCrypt hashes ($2a$, cost 10). Each hash is distinct because of the UNIQUE password_hash constraint.
INSERT INTO users (user_id, email, password_hash, role) VALUES
  ('00000000-0000-0000-0000-000000000001', 'admin@example.test',   '$2a$10$Imc43iyGvlPK4KQSGxE9iu2vooCPkB5NLNdvlXx8yVRB5/nUAuUve', 'ADMIN'),
  ('00000000-0000-0000-0000-000000000002', 'player1@example.test', '$2a$10$CZoEApiRq2hASuiyqkfNc.WBasdnGE/nQmgdkSMF./lGpWHVHfPDW', 'PLAYER'),
  ('00000000-0000-0000-0000-000000000003', 'player2@example.test', '$2a$10$lrI4MBf7YuroN2kt/NvnYOk.gG7u5NwYwnXcW4FINgbSxvjsKZBIG', 'PLAYER'),
  ('00000000-0000-0000-0000-000000000004', 'player3@example.test', '$2a$10$7cLM0cBjnrFPmKuQQXMyheTgb6odbbhqVKdjMDvMPI7z8hw7bFpL.', 'PLAYER');

SET @today = CURDATE();

INSERT INTO events (id, tournamentTitle, region, pdga, tournamentDirector, capacity, externalLink, status,
                    tournamentDateStart, tournamentDateEnd, registrationStart, registrationEnd) VALUES
  -- OPEN: registration running
  (1, 'Test Open Warszawa', 'Mazowieckie', 'C-tier', 'Jan Testowy', '72', 'https://example.test/events/1', 'ACTIVE',
   DATE_FORMAT(@today + INTERVAL 21 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 22 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today - INTERVAL 7 DAY, '%Y-%m-%d'),  DATE_FORMAT(@today + INTERVAL 14 DAY, '%Y-%m-%d')),
  (2, 'Krakow Disc Golf Cup', 'Malopolskie', 'B-tier', 'Anna Przykladowa', '90', 'https://example.test/events/2', 'ACTIVE',
   DATE_FORMAT(@today + INTERVAL 35 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 36 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today - INTERVAL 1 DAY, '%Y-%m-%d'),  DATE_FORMAT(@today + INTERVAL 28 DAY, '%Y-%m-%d')),
  (3, 'Wroclaw Doubles (one day)', 'Dolnoslaskie', NULL, 'Piotr Probny', NULL, NULL, 'ACTIVE',
   DATE_FORMAT(@today + INTERVAL 10 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 10 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today - INTERVAL 20 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 8 DAY, '%Y-%m-%d')),
  -- CLOSED: registration not started yet
  (4, 'Gdansk Summer Classic', 'Pomorskie', 'C-tier', 'Ewa Testowa', '60', 'https://example.test/events/4', 'ACTIVE',
   DATE_FORMAT(@today + INTERVAL 70 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 71 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today + INTERVAL 14 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 60 DAY, '%Y-%m-%d')),
  -- CLOSED: no registration start date
  (5, 'Poznan Club League (TBA)', 'Wielkopolskie', NULL, NULL, NULL, NULL, 'ACTIVE',
   DATE_FORMAT(@today + INTERVAL 90 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 90 DAY, '%Y-%m-%d'),
   NULL, NULL),
  -- CLOSED: registration already ended, tournament upcoming
  (6, 'Lodz Autumn Open', 'Lodzkie', 'C-tier', 'Jan Testowy', '54', 'https://example.test/events/6', 'ACTIVE',
   DATE_FORMAT(@today + INTERVAL 3 DAY, '%Y-%m-%d'),  DATE_FORMAT(@today + INTERVAL 4 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today - INTERVAL 30 DAY, '%Y-%m-%d'), DATE_FORMAT(@today - INTERVAL 2 DAY, '%Y-%m-%d')),
  -- PASSED: ended less than two weeks ago
  (7, 'Lublin Masters', 'Lubelskie', 'B-tier', 'Anna Przykladowa', '72', 'https://example.test/events/7', 'ACTIVE',
   DATE_FORMAT(@today - INTERVAL 6 DAY, '%Y-%m-%d'),  DATE_FORMAT(@today - INTERVAL 5 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today - INTERVAL 40 DAY, '%Y-%m-%d'), DATE_FORMAT(@today - INTERVAL 10 DAY, '%Y-%m-%d')),
  -- ARCHIVED: ended more than two weeks ago
  (8, 'Szczecin Spring Tour', 'Zachodniopomorskie', 'C-tier', 'Piotr Probny', '48', NULL, 'ACTIVE',
   DATE_FORMAT(@today - INTERVAL 60 DAY, '%Y-%m-%d'), DATE_FORMAT(@today - INTERVAL 59 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today - INTERVAL 90 DAY, '%Y-%m-%d'), DATE_FORMAT(@today - INTERVAL 65 DAY, '%Y-%m-%d')),
  -- Soft-deleted: must not appear in the UI
  (9, 'Deleted Test Event', 'Mazowieckie', NULL, NULL, '30', NULL, 'DELETED',
   DATE_FORMAT(@today + INTERVAL 15 DAY, '%Y-%m-%d'), DATE_FORMAT(@today + INTERVAL 15 DAY, '%Y-%m-%d'),
   DATE_FORMAT(@today - INTERVAL 5 DAY, '%Y-%m-%d'),  DATE_FORMAT(@today + INTERVAL 10 DAY, '%Y-%m-%d'));

-- Example reminder email without reminder_datetime: EventReminderScheduler ignores reminder_enabled and sends
-- whenever reminder_datetime has passed, so a date here would trigger sends to the fake accounts.
UPDATE events
SET email_subject = 'Przypomnienie: zapisy na Test Open Warszawa',
    email_template = 'Czesc! Zapisy na turniej Test Open Warszawa trwaja. Do zobaczenia na polu!'
WHERE id = 1;

INSERT INTO user_event (id, user_id, event_id) VALUES
  (UUID(), '00000000-0000-0000-0000-000000000002', 1),
  (UUID(), '00000000-0000-0000-0000-000000000002', 6),
  (UUID(), '00000000-0000-0000-0000-000000000002', 7),
  (UUID(), '00000000-0000-0000-0000-000000000003', 1),
  (UUID(), '00000000-0000-0000-0000-000000000003', 2),
  (UUID(), '00000000-0000-0000-0000-000000000004', 8);
