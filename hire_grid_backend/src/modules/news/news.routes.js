const express = require("express");
const router = express.Router();
const newsController = require("./news.controller");
const authenticate = require("../../middlewares/auth.middleware");
const authorize = require("../../middlewares/role.middleware");
const { sensitiveActionRateLimiter } = require("../../middlewares/rateLimit.middleware");

// Require authentication for all news routes
router.use(authenticate);

// Student Endpoint: app only (controller strictly enforces x-platform !== 'web')
router.get("/published", (req, res, next) => newsController.getPublishedNews(req, res, next));

// Admin & Content Manager Management Endpoints
router.get("/", authorize("admin", "content_manager"), (req, res, next) => newsController.getAllNewsAdmin(req, res, next));
router.get("/:id", authorize("admin", "content_manager"), (req, res, next) => newsController.getNewsById(req, res, next));
router.post("/", authorize("admin", "content_manager"), sensitiveActionRateLimiter, (req, res, next) => newsController.createNews(req, res, next));
router.put("/:id", authorize("admin", "content_manager"), sensitiveActionRateLimiter, (req, res, next) => newsController.updateNews(req, res, next));
router.delete("/:id", authorize("admin", "content_manager"), (req, res, next) => newsController.deleteNews(req, res, next));
router.patch("/:id/publish", authorize("admin", "content_manager"), (req, res, next) => newsController.publishNews(req, res, next));
router.patch("/:id/unpublish", authorize("admin", "content_manager"), (req, res, next) => newsController.unpublishNews(req, res, next));

module.exports = router;

