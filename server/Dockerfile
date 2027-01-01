FROM node:24-bookworm-slim

WORKDIR /app
ENV NODE_ENV=production

# Install production dependencies from the committed lockfile.
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

# Copy the Express application.
COPY . .

# Run the API without root privileges.
USER node
EXPOSE 5000
CMD ["node", "server.js"]
