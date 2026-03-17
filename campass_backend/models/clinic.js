const mongoose = require('mongoose');

const clinicSchema = new mongoose.Schema({
  name: { type: String, default: "Clinic" },
  queueCount: { type: Number, default: 0 },
  waitTime: { type: Number, default: 0 },
  isOpen: { type: Boolean, default: true }
});

module.exports = mongoose.model('Clinic', clinicSchema);