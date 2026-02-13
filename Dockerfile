# ===== STAGE 1: Build =====
FROM node:18-alpine AS builder

WORKDIR /app

# Copier les fichiers de dépendances (changent rarement)
COPY package*.json ./

# Installer TOUTES les dépendances (dont dev)
RUN npm ci

# Copier le code source (change souvent)
COPY . .

# Linter
RUN npm run lint

# Tests
RUN npm test

# Build (si nécessaire)
RUN mkdir -p dist && cp -r src/* dist/

# ===== STAGE 2: Production =====
FROM node:18-alpine AS production

# Métadonnées
LABEL org.opencontainers.image.source="https://github.com/${GITHUB_REPOSITORY}"
LABEL org.opencontainers.image.description="Industrial Docker pipeline demo"
LABEL org.opencontainers.image.licenses="MIT"

# Créer un utilisateur non-root
RUN addgroup -g 1001 -S nodejs && \
    adduser -S nodejs -u 1001

WORKDIR /app

# Copier uniquement les dépendances de production
COPY package*.json ./
RUN npm ci --only=production && npm cache clean --force

# Copier l'application depuis builder
COPY --from=builder --chown=nodejs:nodejs /app/dist ./dist
COPY --from=builder --chown=nodejs:nodejs /app/src ./src

# Changer vers l'utilisateur non-root
USER nodejs

# Healthcheck
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3000/health', (r) => {process.exit(r.statusCode !== 200)})"

# Port
EXPOSE 3000

# Commande
CMD ["node", "src/index.js"]

# ===== STAGE 3: Development (optionnel) =====
FROM production AS development

# Copier les dev dependencies
COPY package*.json ./
RUN npm ci

# Utiliser nodemon pour le hot-reload
RUN npm install -g nodemon
CMD ["nodemon", "src/index.js"]
