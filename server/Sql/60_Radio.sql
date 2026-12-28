-- 60_Radio.sql : FM Radio settings (run once in SSMS; safe to run again, it never overwrites your edits).
-- Channels are Settings rows named Radio.S01, Radio.S02 ... Edit them in the admin Settings page.
-- Value format:  Group|Name|Frequency|StreamLink|LogoFile
--   Group      = local (shows under "Aruppukottai") or all (shows under "All FM")
--   StreamLink = the live audio link (http or https). Empty = the app shows "Link coming soon".
--   LogoFile   = optional picture file name in the media folder.
SET NOCOUNT ON;

DECLARE @tbl nvarchar(300) = (
  SELECT TOP 1 QUOTENAME(s.name) + N'.' + QUOTENAME(t.name)
  FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
  WHERE EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = N'KeyName')
    AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = N'Value')
    AND EXISTS (SELECT 1 FROM sys.columns c WHERE c.object_id = t.object_id AND c.name = N'IsPublic'));

IF @tbl IS NULL
BEGIN
  RAISERROR(N'Settings table not found (needs columns KeyName, Value, IsPublic).', 16, 1);
  RETURN;
END

CREATE TABLE #radio (k nvarchar(100) NOT NULL, v nvarchar(1000) NOT NULL, d nvarchar(400) NOT NULL);
INSERT INTO #radio (k, v, d) VALUES
 (N'Radio.Enabled', N'1', N'1 = FM Radio is live on Home, 0 = shows Coming soon'),
 (N'Radio.S01', N'local|Suryan FM||', N'Radio channel 1  (Group|Name|Frequency|StreamLink|LogoFile)'),
 (N'Radio.S02', N'local|Hello FM||', N'Radio channel 2'),
 (N'Radio.S03', N'local|Radio Mirchi||', N'Radio channel 3'),
 (N'Radio.S04', N'local|Big FM||', N'Radio channel 4'),
 (N'Radio.S05', N'local|AIR Madurai FM||', N'Radio channel 5'),
 (N'Radio.S06', N'all|Radio City||', N'Radio channel 6'),
 (N'Radio.S07', N'all|Chennai Live||', N'Radio channel 7'),
 (N'Radio.S08', N'all|Tamil Hits||', N'Radio channel 8');

DECLARE @sql nvarchar(max) = N'
INSERT INTO ' + @tbl + N' (KeyName, [Value], [Description], IsPublic, UpdatedAt)
SELECT r.k, r.v, r.d, 1, SYSUTCDATETIME()
FROM #radio r
WHERE NOT EXISTS (SELECT 1 FROM ' + @tbl + N' s WHERE s.KeyName = r.k);';
EXEC sys.sp_executesql @sql;

DROP TABLE #radio;
PRINT N'Radio settings added. Now paste the stream links into Radio.S01 ... in the admin Settings page.';
