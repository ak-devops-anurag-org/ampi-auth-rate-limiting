FROM node:20-alpine

WORKDIR /usr/src/app

# Copy manifests first to leverage Docker layer caching for production dependencies
COPY package*.json ./
RUN npm ci --omit=dev

# Copy application source owned by the built-in non-root node user
COPY --chown=node:node . .

USER node

ENV NODE_ENV=production
ENV PORT=3000

EXPOSE 3000

CMD ["node", "server.js"]
