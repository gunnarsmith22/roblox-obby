-- 83.456 -> "1:23.45"
return function(seconds: number): string
	local hundredths = math.floor(seconds * 100 + 1e-6)
	return string.format("%d:%02d.%02d", hundredths // 6000, hundredths // 100 % 60, hundredths % 100)
end
