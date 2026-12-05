#!/usr/bin/env bash
set -e

APP_DIR="playground"

# Skip if already scaffolded (e.g., resuming a Codespace or prebuild)
if [ -d "$APP_DIR" ]; then
  echo "Laravel project already exists in $APP_DIR."
  exit 0
fi

echo "Creating latest Laravel project in $APP_DIR..."
composer create-project laravel/laravel "$APP_DIR" --no-interaction

cd "$APP_DIR"

# Ensure SQLite database and migrations are ready
touch database/database.sqlite
php artisan migrate --force

# Patch bootstrap/app.php to trust GitHub Codespaces reverse proxy
php -r '
$file = "bootstrap/app.php";
$content = file_get_contents($file);
if (!str_contains($content, "trustProxies")) {
    $content = preg_replace(
        "/->withMiddleware\(function\s*\(Middleware \$middleware\)(?::\s*void)?\s*\{/",
        "$0\n        \$middleware->trustProxies(at: '\''*'\'');",
        $content,
        1
    );
    file_put_contents($file, $content);
}
'

# Patch AppServiceProvider.php to force HTTPS URLs inside Codespaces
php -r '
$file = "app/Providers/AppServiceProvider.php";
$content = file_get_contents($file);
if (!str_contains($content, "forceScheme")) {
    $content = str_replace(
        "use Illuminate\\Support\\ServiceProvider;",
        "use Illuminate\\Support\\ServiceProvider;\nuse Illuminate\\Support\\Facades\\URL;",
        $content
    );
    $content = preg_replace(
        "/public function boot\(\)(?::\s*void)?\s*\{/",
        "$0\n        if (env('\''CODESPACES'\'')) {\n            URL::forceScheme('\''https'\'');\n        }",
        $content,
        1
    );
    file_put_contents($file, $content);
}
'

# Install and compile frontend assets
npm install
npm run build
