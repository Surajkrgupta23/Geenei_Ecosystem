<?php
/**
 * ImageResizer Helper
 * Resizes and optimizes uploaded images according to configured app dimensions using GD.
 */

declare(strict_types=1);

class ImageResizer {
    /**
     * Smart center-crop cover resize (ideal for backgrounds: 1080x1920, 1920x1080)
     */
    public static function resizeCover(string $sourcePath, string $targetPath, int $targetWidth, int $targetHeight, int $quality = 90): bool {
        if (!file_exists($sourcePath)) return false;
        
        $imageInfo = @getimagesize($sourcePath);
        if (!$imageInfo) return false;

        [$origW, $origH, $type] = $imageInfo;
        $srcImg = match($type) {
            IMAGETYPE_JPEG => @imagecreatefromjpeg($sourcePath),
            IMAGETYPE_PNG  => @imagecreatefrompng($sourcePath),
            IMAGETYPE_WEBP => @imagecreatefromwebp($sourcePath),
            default        => null
        };

        if (!$srcImg) return false;

        $srcRatio = $origW / $origH;
        $targetRatio = $targetWidth / $targetHeight;

        if ($srcRatio > $targetRatio) {
            // Source is wider than target ratio
            $cropH = $origH;
            $cropW = (int)round($origH * $targetRatio);
            $cropX = (int)round(($origW - $cropW) / 2);
            $cropY = 0;
        } else {
            // Source is taller than target ratio
            $cropW = $origW;
            $cropH = (int)round($origW / $targetRatio);
            $cropX = 0;
            $cropY = (int)round(($origH - $cropH) / 2);
        }

        $destImg = imagecreatetruecolor($targetWidth, $targetHeight);

        if (str_ends_with(strtolower($targetPath), '.webp')) {
            imagealphablending($destImg, false);
            imagesavealpha($destImg, true);
            $transparent = imagecolorallocatealpha($destImg, 0, 0, 0, 127);
            imagefill($destImg, 0, 0, $transparent);
            imagecopyresampled($destImg, $srcImg, 0, 0, $cropX, $cropY, $targetWidth, $targetHeight, $cropW, $cropH);
            imagewebp($destImg, $targetPath, 85);
        } elseif ($type === IMAGETYPE_PNG || str_ends_with(strtolower($targetPath), '.png')) {
            imagealphablending($destImg, false);
            imagesavealpha($destImg, true);
            $transparent = imagecolorallocatealpha($destImg, 0, 0, 0, 127);
            imagefill($destImg, 0, 0, $transparent);
            imagecopyresampled($destImg, $srcImg, 0, 0, $cropX, $cropY, $targetWidth, $targetHeight, $cropW, $cropH);
            imagepng($destImg, $targetPath, 8);
        } else {
            imagecopyresampled($destImg, $srcImg, 0, 0, $cropX, $cropY, $targetWidth, $targetHeight, $cropW, $cropH);
            imagejpeg($destImg, $targetPath, $quality);
        }

        imagedestroy($srcImg);
        imagedestroy($destImg);
        return true;
    }

    /**
     * Fit inside box with centered alignment (ideal for app logos: 512x512)
     */
    public static function resizeFit(string $sourcePath, string $targetPath, int $boxWidth, int $boxHeight, int $quality = 90): bool {
        if (!file_exists($sourcePath)) return false;

        $imageInfo = @getimagesize($sourcePath);
        if (!$imageInfo) return false;

        [$origW, $origH, $type] = $imageInfo;
        $srcImg = match($type) {
            IMAGETYPE_JPEG => @imagecreatefromjpeg($sourcePath),
            IMAGETYPE_PNG  => @imagecreatefrompng($sourcePath),
            IMAGETYPE_WEBP => @imagecreatefromwebp($sourcePath),
            default        => null
        };

        if (!$srcImg) return false;

        $ratio = min($boxWidth / $origW, $boxHeight / $origH);
        $newW = (int)round($origW * $ratio);
        $newH = (int)round($origH * $ratio);
        $offsetX = (int)round(($boxWidth - $newW) / 2);
        $offsetY = (int)round(($boxHeight - $newH) / 2);

        $destImg = imagecreatetruecolor($boxWidth, $boxHeight);

        if (str_ends_with(strtolower($targetPath), '.webp')) {
            imagealphablending($destImg, false);
            imagesavealpha($destImg, true);
            $transparent = imagecolorallocatealpha($destImg, 0, 0, 0, 127);
            imagefill($destImg, 0, 0, $transparent);
            imagecopyresampled($destImg, $srcImg, $offsetX, $offsetY, 0, 0, $newW, $newH, $origW, $origH);
            imagewebp($destImg, $targetPath, 85);
        } elseif ($type === IMAGETYPE_PNG || str_ends_with(strtolower($targetPath), '.png')) {
            imagealphablending($destImg, false);
            imagesavealpha($destImg, true);
            $transparent = imagecolorallocatealpha($destImg, 0, 0, 0, 127);
            imagefill($destImg, 0, 0, $transparent);
            imagecopyresampled($destImg, $srcImg, $offsetX, $offsetY, 0, 0, $newW, $newH, $origW, $origH);
            imagepng($destImg, $targetPath, 8);
        } else {
            $white = imagecolorallocate($destImg, 255, 255, 255);
            imagefill($destImg, 0, 0, $white);
            imagecopyresampled($destImg, $srcImg, $offsetX, $offsetY, 0, 0, $newW, $newH, $origW, $origH);
            imagejpeg($destImg, $targetPath, $quality);
        }

        imagedestroy($srcImg);
        imagedestroy($destImg);
        return true;
    }

    /**
     * Auto-detect and build base URL of the backend
     */
    public static function getBaseUrl(): string {
        $isHttps = (!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off')
            || (isset($_SERVER['SERVER_PORT']) && (int)$_SERVER['SERVER_PORT'] === 443)
            || (isset($_SERVER['HTTP_X_FORWARDED_PROTO']) && strtolower($_SERVER['HTTP_X_FORWARDED_PROTO']) === 'https');
        $protocol = $isHttps ? 'https://' : 'http://';
        $host = $_SERVER['HTTP_HOST'] ?? 'localhost';

        // Dynamically detect backend root across local (/CP-APPP/.../backend/) and live (/cp_backend/)
        $script = str_replace('\\', '/', $_SERVER['SCRIPT_NAME'] ?? '');
        foreach (['/api/', '/admin/', '/database/'] as $marker) {
            $pos = strrpos($script, $marker);
            if ($pos !== false) {
                $basePath = rtrim(substr($script, 0, $pos), '/') . '/';
                return $protocol . $host . $basePath;
            }
        }

        $backendIndex = strpos($script, '/backend/');
        if ($backendIndex !== false) {
            $basePath = substr($script, 0, $backendIndex + 9);
            return $protocol . $host . $basePath;
        }

        return $protocol . $host . '/';
    }
}
