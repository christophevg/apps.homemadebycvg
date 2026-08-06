# Single image containing all Flask/Quart apps + Nginx reverse proxy
# Built with Podman, runs with Docker
#
# This image bundles all apps from the apps.homemadebycvg repository
# into a single container with an Nginx reverse proxy.

FROM python:3.11-slim

# Install system dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    nginx \
    supervisor \
    git \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/log/supervisor \
    && mkdir -p /var/log/nginx \
    && rm -f /etc/nginx/sites-enabled/default \
    && sed -i 's/^daemon .*;/daemon off;/' /etc/nginx/nginx.conf

# Set working directory
WORKDIR /app

# Copy all app source code first (needed for their requirements files)
COPY frontpage/ /app/apps/frontpage
COPY hello/ /app/apps/hello/
COPY parking/ /app/apps/parking/
COPY nationofpositivity/ /app/apps/nationofpositivity/
COPY homemadebycvg/ /app/apps/homemadebycvg/
COPY getijden/ /app/apps/getijden/
COPY letmelearn/ /app/apps/letmelearn/
COPY baseweb-demo/ /app/apps/baseweb-demo/
COPY howifeel/ /app/apps/howifeel/
COPY oatk/ /app/apps/oatk/
COPY roomz/ /app/apps/roomz/

# Copy apps.yaml
COPY apps.yaml /app/apps/apps.yaml

# Install common dependencies

# Upgrade pip
RUN pip install --root-user-action=ignore -U pip

# Pin gunicorn version for eventlet compatibility
RUN pip install --root-user-action=ignore --no-cache-dir gunicorn==25.3.0 eventlet

# Install uv
RUN pip install --root-user-action=ignore uv

# Install each app's dependencies from their requirements files
# Prefer requirements.base.txt (clean deps) over requirements.txt (frozen with all transitive deps)
RUN set -e; \
  for app in hello parking nationofpositivity homemadebycvg getijden letmelearn howifeel oatk; do \
    echo "Installing dependencies for $app..."; \
    if [ -f /app/apps/$app/requirements.base.txt ]; then \
        pip install --root-user-action=ignore --no-cache-dir -r /app/apps/$app/requirements.base.txt; \
    elif [ -f /app/apps/$app/requirements.txt ]; then \
        pip install --root-user-action=ignore --no-cache-dir -r /app/apps/$app/requirements.txt; \
    else \
        echo "No requirements found for $app"; \
    fi; \
  done

# Limit baseweb and oatk version
RUN pip install --root-user-action=ignore -U "baseweb<0.5.0"
RUN pip install --root-user-action=ignore -U "oatk<0.2.0"



# Sync uv-based apps
RUN set -e; \
  for app in frontpage baseweb-demo roomz; do \
    if [ -f /app/apps/$app/pyproject.toml ]; then \
      uv --project /app/apps/$app sync; \
    fi; \
  done

# Copy nginx configuration
COPY nginx.conf /etc/nginx/nginx.conf
COPY block.conf /etc/nginx/block.conf
COPY gzip.conf /etc/nginx/gzip.conf
COPY robots.txt /etc/nginx/robots.txt

# Copy supervisor configuration
COPY supervisord.conf /etc/supervisor/conf.d/supervisord.conf

# Copy entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Copy strip-env wrapper script
COPY strip-env.sh /strip-env.sh
RUN chmod +x /strip-env.sh

# Create necessary directories
RUN mkdir -p /var/log/nginx /var/log/supervisor /tmp

# Expose port 80 for nginx
EXPOSE 80

# Use entrypoint script to ensure clean startup
CMD ["/entrypoint.sh"]
