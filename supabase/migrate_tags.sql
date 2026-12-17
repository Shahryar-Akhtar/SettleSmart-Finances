-- This script will convert all existing usernames (e.g., user#1234) into 6-digit alphanumeric tags.
-- It works by taking the MD5 hash of their ID and grabbing the first 6 characters, then converting them to uppercase.

UPDATE public.profiles
SET username = UPPER(SUBSTRING(MD5(id::text) FROM 1 FOR 6))
WHERE username LIKE '%#%';
