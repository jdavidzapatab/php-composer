<?php

// Sample PHP file to test the built-in php server.
// podman run --rm --userns=keep-id -p 8000:8000 -v "$(pwd):/var/www" docker.io/davidzapata/php-composer:8.6 php -S 0.0.0.0:8000 index.php
phpinfo();