const express = require('express');
const mongoose = require('mongoose');
const cors = require('cors');
require('dotenv').config();

const Clinic = require('./models/clinic');

const app = express();
app.use(cors());
app.use(express.json());

// ── Shared ticket schema factory ─────────────────────────────────────────────
function makeTicketModel(name) {
  const schema = new mongoose.Schema({
    name:         String,
    purpose:      String,
    ticketNumber: String,
    status:       { type: String, enum: ['waiting', 'serving'], default: 'waiting' },
    servedAt:     { type: Date, default: null },
    createdAt:    { type: Date, default: Date.now },
  });
  return mongoose.model(name, schema);
}

const ClinicTicket     = makeTicketModel('ClinicTicket');
const AdmissionsTicket = makeTicketModel('AdmissionsTicket');
const RegistrarTicket  = makeTicketModel('RegistrarTicket');
const FinanceTicket    = makeTicketModel('FinanceTicket');

// ── Office counter schema ────────────────────────────────────────────────────
const officeSchema = new mongoose.Schema({
  name:       String,
  isOpen:     { type: Boolean, default: true },
  queueCount: { type: Number, default: 0 },
});
const Office = mongoose.model('Office', officeSchema);

// ── MongoDB Connection ───────────────────────────────────────────────────────
mongoose.connect(process.env.MONGO_URI)
  .then(async () => {
    console.log("✅ Successfully connected to MongoDB Atlas");
    // Seed offices
    const offices = ['Clinic', 'Admissions', 'Registrar', 'Finance'];
    for (const name of offices) {
      await Office.findOneAndUpdate({ name }, { name }, { upsert: true });
    }
    console.log("✅ Offices seeded");
    startAutoExpireWatcher();
  })
  .catch(err => { console.error("❌ MongoDB error:", err); process.exit(1); });

// ── Auto-expire watcher ──────────────────────────────────────────────────────
const SERVING_TIMEOUT_MS = 5 * 60 * 1000;

async function expireAndPromote(TicketModel) {
  const cutoff  = new Date(Date.now() - SERVING_TIMEOUT_MS);
  const expired = await TicketModel.find({ status: 'serving', servedAt: { $lte: cutoff } });
  for (const ticket of expired) {
    await TicketModel.findByIdAndDelete(ticket._id);
    const next = await TicketModel.findOne({ status: 'waiting' }).sort({ createdAt: 1 });
    if (next) { next.status = 'serving'; next.servedAt = new Date(); await next.save(); }
  }
}

function startAutoExpireWatcher() {
  setInterval(async () => {
    try {
      await expireAndPromote(ClinicTicket);
      await expireAndPromote(AdmissionsTicket);
      await expireAndPromote(RegistrarTicket);
      await expireAndPromote(FinanceTicket);
    } catch (err) { console.error("Auto-expire error:", err.message); }
  }, 30 * 1000);
}

// ── Helper: promote next ─────────────────────────────────────────────────────
async function promoteNext(TicketModel) {
  const serving = await TicketModel.findOne({ status: 'serving' });
  if (!serving) {
    const next = await TicketModel.findOne({ status: 'waiting' }).sort({ createdAt: 1 });
    if (next) { next.status = 'serving'; next.servedAt = new Date(); await next.save(); }
  }
}

// ── Route factory ────────────────────────────────────────────────────────────
function registerOfficeRoutes(app, path, TicketModel, officeName) {

  // GET /api/:office
  app.get(`/api/${path}`, async (req, res) => {
    try {
      const office = await Office.findOne({ name: officeName });
      const count  = await TicketModel.countDocuments();
      res.json({ ...office._doc, queueCount: count });
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // GET /api/:office/serving
  app.get(`/api/${path}/serving`, async (req, res) => {
    try {
      const ticket = await TicketModel.findOne({ status: 'serving' });
      if (!ticket) return res.json({ ticketNumber: null, secondsRemaining: null });
      const elapsed   = Date.now() - (ticket.servedAt?.getTime() ?? Date.now());
      const remaining = Math.max(0, Math.floor((SERVING_TIMEOUT_MS - elapsed) / 1000));
      res.json({ ticketNumber: ticket.ticketNumber, secondsRemaining: remaining });
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // GET /api/:office/ticket/:id
  app.get(`/api/${path}/ticket/:id`, async (req, res) => {
    try {
      const ticket = await TicketModel.findById(req.params.id);
      if (!ticket) return res.status(404).json({ message: "Ticket not found" });
      const elapsed   = ticket.servedAt ? Date.now() - ticket.servedAt.getTime() : 0;
      const remaining = ticket.status === 'serving'
        ? Math.max(0, Math.floor((SERVING_TIMEOUT_MS - elapsed) / 1000)) : null;
      res.json({ _id: ticket._id, ticketNumber: ticket.ticketNumber,
        status: ticket.status, name: ticket.name, secondsRemaining: remaining });
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // POST /api/:office/join
  app.post(`/api/${path}/join`, async (req, res) => {
    try {
      const { name, purpose } = req.body;
      const office = await Office.findOneAndUpdate(
        { name: officeName }, { $inc: { queueCount: 1 } }, { new: true }
      );
      const ticketNumber = office.queueCount.toString().padStart(3, '0');
      const isFirst      = (await TicketModel.countDocuments()) === 0;
      const newTicket    = await TicketModel.create({
        name, purpose, ticketNumber,
        status:   isFirst ? 'serving' : 'waiting',
        servedAt: isFirst ? new Date() : null,
      });
      res.status(201).json(newTicket);
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // DELETE /api/:office/cancel/:id
  app.delete(`/api/${path}/cancel/:id`, async (req, res) => {
    try {
      const deleted = await TicketModel.findByIdAndDelete(req.params.id);
      if (!deleted) return res.status(404).json({ message: "Ticket not found" });
      await promoteNext(TicketModel);
      res.json({ message: "Deleted successfully" });
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // POST /api/:office/next
  app.post(`/api/${path}/next`, async (req, res) => {
    try {
      await TicketModel.findOneAndDelete({ status: 'serving' });
      const next = await TicketModel.findOne({ status: 'waiting' }).sort({ createdAt: 1 });
      if (next) { next.status = 'serving'; next.servedAt = new Date(); await next.save(); }
      res.json(await TicketModel.find().sort({ createdAt: 1 }));
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // GET /api/:office/queue  (admin)
  app.get(`/api/${path}/queue`, async (req, res) => {
    try {
      const tickets = await TicketModel.find().sort({ createdAt: 1 });
      res.json(tickets);
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // POST /api/:office/skip/:id  (admin)
  app.post(`/api/${path}/skip/:id`, async (req, res) => {
    try {
      const ticket = await TicketModel.findById(req.params.id);
      if (!ticket) return res.status(404).json({ message: "Ticket not found" });
      if (ticket.status === 'serving')
        return res.status(400).json({ message: "Cannot skip a serving ticket" });
      ticket.createdAt = new Date();
      await ticket.save();
      res.json({ message: "Ticket moved to back of line" });
    } catch (e) { res.status(500).json({ message: e.message }); }
  });

  // DELETE /api/:office/reset  (dev only)
  app.delete(`/api/${path}/reset`, async (req, res) => {
    try {
      const result = await TicketModel.deleteMany({});
      res.json({ message: `Cleared ${result.deletedCount} tickets` });
    } catch (e) { res.status(500).json({ message: e.message }); }
  });
}

// ── Register all 4 offices ───────────────────────────────────────────────────
registerOfficeRoutes(app, 'clinic',     ClinicTicket,     'Clinic');
registerOfficeRoutes(app, 'admissions', AdmissionsTicket, 'Admissions');
registerOfficeRoutes(app, 'registrar',  RegistrarTicket,  'Registrar');
registerOfficeRoutes(app, 'finance',    FinanceTicket,    'Finance');

// ── Start Server ─────────────────────────────────────────────────────────────
const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`🚀 Campass Backend running on port ${PORT}`));