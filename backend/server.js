// backend/server.js - Updated server with user routes
import express from 'express';
import mongoose from 'mongoose';
import cors from 'cors';
import helmet from 'helmet';
import dotenv from 'dotenv';
import http from 'http';
import jwt from 'jsonwebtoken';
import { Server as SocketIOServer } from 'socket.io';
import { initializeRealtimeGateway, emitPublic, getOnlineUsersCount } from './services/realtimeGateway.js';
import { isFirebaseAdminConfigured } from './services/firebaseAdmin.js';
import ChatMessage from './models/ChatMessage.js';
import { authorizeChatRoom, isDirectRoom, normalizeRoomName, saveAndBroadcastChatMessage, toSocketRoomName } from './services/chatService.js';

// Import routes
import authRoutes from './routes/auth.js';
import userRoutes from './routes/users.js';
import exerciseRoutes from './routes/exercises.js';
import planRoutes from './routes/plans.js';
import workoutRoutes from './routes/workouts.js';
import mealRoutes from './routes/meals.js';
import nutritionRoutes from './routes/nutrition.js';
import analyticsRoutes from './routes/analytics.js';
import dashboardRoutes from './routes/dashboard.js';
import reviewRoutes from './routes/reviews.js';
import syncRoutes from './routes/sync.js';
import workoutSplitsRoutes from './routes/workoutSplits.js';
import intelligenceRoutes from './routes/intelligence.js';
import sseRoutes from './routes/sse.js';
import bodyMetricsRoutes from './routes/bodyMetrics.js';
import achievementRoutes from './routes/achievements.js';
import postRoutes from './routes/posts.js';
import chatRoutes from './routes/chat.js';
import cardioRoutes from './routes/cardio.js';
import notificationRoutes from './routes/notifications.js';
import userDataRoutes from './routes/userData.js';

// Import rate limiters
import { generalLimiter, settingsLimiter, authLimiter } from './middleware/rateLimiter.js';
import rateLimit from 'express-rate-limit';
import './config/cloudinary.js';

dotenv.config();

const app = express();
const PORT = process.env.PORT || 5000;

// Security HTTP headers
app.use(helmet({
  contentSecurityPolicy: false, // Disabled for flexibility with frontend embeds/Vite dev
  crossOriginEmbedderPolicy: false
}));

// Configured CORS origins
const envOrigins = process.env.ALLOWED_ORIGINS ? process.env.ALLOWED_ORIGINS.split(',').map(s => s.trim()) : [];
const defaultAllowedOrigins = [
  'http://localhost:3000',
  'http://localhost:3007', 
  'http://localhost:5173',
  'http://localhost:8080',
  'http://localhost:5000',
  'https://grindx-workout-tracker.onrender.com',
  'https://workout-tracker-frontend.onrender.com',
  'https://gymtracker-app.onrender.com',
  'https://grind-x-workout-tracker.netlify.app'
];
const allowedOrigins = Array.from(new Set([...defaultAllowedOrigins, ...envOrigins]));
const isAllowedOrigin = (origin) => !origin
  || origin.includes('localhost')
  || origin.includes('127.0.0.1')
  || origin.endsWith('.onrender.com')
  || origin.endsWith('.netlify.app')
  || allowedOrigins.includes(origin);

app.use(cors({
  origin: function (origin, callback) {
    if (isAllowedOrigin(origin)) return callback(null, true);
    
    if (process.env.NODE_ENV === 'production') {
      return callback(new Error('CORS Policy: Origin not allowed'), false);
    }
    
    callback(null, true);
  },
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS', 'PATCH'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'Accept', 'Origin', 'Cache-Control'],
  exposedHeaders: ['X-RateLimit-Limit', 'X-RateLimit-Remaining', 'X-RateLimit-Reset', 'X-New-Token'],
  optionsSuccessStatus: 200,
  preflightContinue: false
}));

app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

// Apply minimal rate limiting for production
app.use('/api/', (req, res, next) => {
  // Skip rate limiting for health checks and essential endpoints
  if (req.path === '/health' || req.path === '/api/health') {
    return next();
  }
  return generalLimiter(req, res, next);
});

// Create auth rate limiter at app initialization
const lightAuthLimiter = rateLimit({
  windowMs: 1 * 60 * 1000, // 1 minute
  max: 30, // 30 requests per minute
  message: { success: false, message: 'Too many auth requests' },
  standardHeaders: true,
  legacyHeaders: false,
  skip: (req) => req.method === 'OPTIONS'
});

// Routes with relaxed rate limiting
app.use('/api/auth', lightAuthLimiter, authRoutes);
app.use('/api/users', userRoutes);
app.use('/api/exercises', exerciseRoutes);
app.use('/api/plans', planRoutes);
app.use('/api/workouts', workoutRoutes);
app.use('/api/meals', mealRoutes);
app.use('/api/nutrition', nutritionRoutes);
app.use('/api/analytics', analyticsRoutes);
app.use('/api/dashboard', dashboardRoutes);
app.use('/api/reviews', reviewRoutes);
app.use('/api/sync', syncRoutes);
app.use('/api/workout-splits', workoutSplitsRoutes);
app.use('/api/intelligence', intelligenceRoutes);
app.use('/api/sse', sseRoutes);
app.use('/api/body-metrics', bodyMetricsRoutes);
app.use('/api/achievements', achievementRoutes);
app.use('/api/posts', postRoutes);
app.use('/api/chat', chatRoutes);
app.use('/api/cardio', cardioRoutes);
app.use('/api/notifications', notificationRoutes);
app.use('/api/user-data', userDataRoutes);

// Enhanced preflight handling
app.use((req, res, next) => {
  // Set CORS headers for all requests
  res.header('Access-Control-Allow-Origin', req.headers.origin || '*');
  res.header('Access-Control-Allow-Credentials', 'true');
  res.header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS, PATCH');
  res.header('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-Requested-With, Accept, Origin, Cache-Control');
  res.header('Access-Control-Expose-Headers', 'X-RateLimit-Limit, X-RateLimit-Remaining, X-RateLimit-Reset');
  
  // Handle preflight requests
  if (req.method === 'OPTIONS') {
    return res.sendStatus(200);
  }
  
  next();
});

// Health check (no rate limiting)
app.get('/api/health', (req, res) => {
  res.header('Access-Control-Allow-Origin', req.headers.origin || '*');
  res.header('Access-Control-Allow-Credentials', 'true');
  res.json({ 
    status: 'OK', 
    message: 'Workout Tracker API is running',
    timestamp: new Date().toISOString(),
    revision: process.env.RENDER_GIT_COMMIT || null,
    fcm: {
      configured: isFirebaseAdminConfigured()
    },
    cors: {
      origin: req.headers.origin,
      allowed: true
    },
    cloudinary: {
      configured: !!(process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY)
    },
    rateLimit: {
      enabled: true,
      message: 'Rate limiting is active'
    }
  });
});

// Error handling middleware
app.use((error, req, res, next) => {
  console.error('Server Error:', error);
  
  // Handle file size limit (5MB)
  if (error.code === 'LIMIT_FILE_SIZE') {
    return res.status(400).json({
      success: false,
      message: 'File too large. Maximum size is 5MB.',
      maxSize: '5MB'
    });
  }
  
  // Handle file type errors
  if (error.message === 'Only image files are allowed!') {
    return res.status(400).json({
      success: false,
      message: 'Only image files are allowed.'
    });
  }
  
  // Handle custom file size error
  if (error.message === 'File size must be less than 5MB') {
    return res.status(400).json({
      success: false,
      message: 'File size must be less than 5MB.',
      maxSize: '5MB'
    });
  }
  
  // Handle multer errors
  if (error.code === 'LIMIT_UNEXPECTED_FILE') {
    return res.status(400).json({
      success: false,
      message: 'Unexpected file field.'
    });
  }
  
  res.status(500).json({
    success: false,
    message: 'Internal server error',
    error: process.env.NODE_ENV === 'development' ? error.message : 'Something went wrong'
  });
});

// 404 handler
app.use('*', (req, res) => {
  res.status(404).json({
    message: 'Route not found',
    path: req.originalUrl
  });
});

// MongoDB connection with DNS fallback
const connectDB = async () => {
  const options = {
    serverSelectionTimeoutMS: 15000,
    socketTimeoutMS: 45000,
    family: 4, // Force IPv4
  };

  console.log('\n🔄 Attempting to connect to MongoDB Atlas...');
  
  const strategies = [
    {
      name: 'Primary SRV Connection',
      uri: process.env.MONGO_URI
    },
    {
      name: 'Backup Connection',
      uri: process.env.MONGO_URI_BACKUP
    }
  ];

  for (const strategy of strategies) {
    if (!strategy.uri) continue;
    
    console.log(`\n📡 Trying: ${strategy.name}`);
    
    for (let attempt = 1; attempt <= 3; attempt++) {
      try {
        await mongoose.connect(strategy.uri, options);
        console.log('✅ Connected to MongoDB successfully!');
        console.log(`📊 Using: ${strategy.name}`);
        console.log('🔧 Cloudinary configured:', !!(process.env.CLOUDINARY_CLOUD_NAME && process.env.CLOUDINARY_API_KEY));
        return;
      } catch (error) {
        console.log(`❌ Attempt ${attempt}/3 failed: ${error.message}`);
        if (attempt < 3) {
          await new Promise(resolve => setTimeout(resolve, 2000));
        }
      }
    }
  }

  // All strategies failed
  console.error('\n🚨 CRITICAL: Cannot connect to MongoDB!');
  console.error('\n📋 SOLUTION:');
  console.error('1. Go to MongoDB Atlas: https://cloud.mongodb.com/');
  console.error('2. Click "Connect" on Cluster0');
  console.error('3. Choose "Connect your application"');
  console.error('4. Copy the connection string');
  console.error('5. Update MONGO_URI in your .env file');
  console.error('6. Make sure to replace <password> with your database user password');
  console.error('7. Make sure to replace <dbname> with: gym-tracker');
  console.error('8. Check if cluster is paused (Resume it if paused)');
  console.error('9. Restart this server\n');
  throw new Error('MongoDB connection failed');
};

// Start server
connectDB()
  .then(() => ChatMessage.createIndexes())
  .then(() => {
    const server = http.createServer(app);
    const io = new SocketIOServer(server, {
      cors: {
        origin: (origin, callback) => callback(null, isAllowedOrigin(origin)),
        credentials: true,
        methods: ['GET', 'POST']
      },
      transports: ['websocket', 'polling']
    });

    io.use((socket, next) => {
      const token = socket.handshake.auth?.token || socket.handshake.headers?.authorization?.replace('Bearer ', '');
      if (!token) return next(new Error('Authentication required'));
      try {
        const decoded = jwt.verify(token, process.env.JWT_SECRET);
        const userId = decoded.id || decoded.userId;
        if (!userId) return next(new Error('Invalid authentication token'));
        socket.userId = userId.toString();
        return next();
      } catch {
        return next(new Error('Invalid authentication token'));
      }
    });
    const connectedUserSockets = new Map();
    const sendAck = (ack, payload) => {
      if (typeof ack === 'function') ack(payload);
    };
    const handleChatRoomMembership = (socket, rawPayload, rawAck, action) => {
      const ack = typeof rawPayload === 'function' ? rawPayload : rawAck;
      const payload = typeof rawPayload === 'function' ? {} : rawPayload;
      const room = normalizeRoomName(payload?.room);
      if (!room) {
        return sendAck(ack, { success: false, message: 'Valid room name is required.' });
      }
      try {
        authorizeChatRoom(room, socket.userId);
      } catch (error) {
        return sendAck(ack, { success: false, message: error.message });
      }
      if (!isDirectRoom(room)) socket[action](toSocketRoomName(room));
      return sendAck(ack, { success: true, room });
    };

    initializeRealtimeGateway(io, {
      getOnlineUsersCount: () => connectedUserSockets.size
    });

    io.on('connection', (socket) => {
      socket.join(`user:${socket.userId}`);
      socket.join(toSocketRoomName('general'));

      const userSockets = connectedUserSockets.get(socket.userId) || new Set();
      userSockets.add(socket.id);
      connectedUserSockets.set(socket.userId, userSockets);

      socket.emit('realtime:ready', { type: 'realtime:ready', timestamp: new Date().toISOString() });
      emitPublic('chat:online_count', { count: getOnlineUsersCount() });

      socket.on('chat:join', (payload, ack) => handleChatRoomMembership(socket, payload, ack, 'join'));
      socket.on('chat:leave', (payload, ack) => handleChatRoomMembership(socket, payload, ack, 'leave'));

      socket.on('chat:send', async (rawPayload, rawAck) => {
        const ack = typeof rawPayload === 'function' ? rawPayload : rawAck;
        const payload = typeof rawPayload === 'function' ? {} : rawPayload;
        try {
          const { message, deduplicated } = await saveAndBroadcastChatMessage({
            senderId: socket.userId,
            room: payload?.room,
            message: payload?.message,
            messageType: payload?.messageType,
            attachment: payload?.attachment,
            clientMessageId: payload?.clientMessageId,
            senderName: payload?.senderName
          });
          sendAck(ack, { success: true, data: message, message, deduplicated });
        } catch (error) {
          sendAck(ack, {
            success: false,
            message: error.statusCode ? error.message : 'Unable to send chat message'
          });
        }
      });

      socket.on('chat:typing', (payload = {}) => {
        const room = normalizeRoomName(payload?.room, { defaultRoom: 'general' });
        if (!room || isDirectRoom(room) || !socket.rooms.has(toSocketRoomName(room))) return;
        const userName = typeof payload?.userName === 'string' && payload.userName.trim()
          ? payload.userName.trim()
          : undefined;
        socket.to(toSocketRoomName(room)).emit('chat:typing', {
          type: 'chat:typing',
          room,
          userId: socket.userId,
          ...(userName ? { userName } : {}),
          isTyping: Boolean(payload?.isTyping),
          timestamp: new Date().toISOString()
        });
      });

      socket.on('disconnect', () => {
        const sockets = connectedUserSockets.get(socket.userId);
        if (sockets) {
          sockets.delete(socket.id);
          if (sockets.size === 0) {
            connectedUserSockets.delete(socket.userId);
          }
        }
        emitPublic('chat:online_count', { count: getOnlineUsersCount() });
      });
    });

    server.listen(PORT, () => {
      console.log(`🚀 Server running on port ${PORT}`);
      console.log(`📡 API Health: http://localhost:${PORT}/api/health`);
    });
    
    server.on('error', (err) => {
      if (err.code === 'EADDRINUSE') {
        console.log(`❌ Port ${PORT} is already in use!`);
        console.log('💡 Please stop any other processes using port 5000 and try again.');
        console.log('🔧 You can run: netstat -ano | findstr :5000 to find the process');
        process.exit(1);
      } else {
        console.error('❌ Server error:', err);
        process.exit(1);
      }
    });
  })
  .catch((error) => {
    console.error('❌ Failed to start server:', error.message);
    process.exit(1);
  });

export default app;
