// Triggering redeploy to get URL
const { onRequest } = require("firebase-functions/v2/https");
const axios = require("axios");
const { defineSecret } = require("firebase-functions/params");

// Define o segredo que será acessado do Secret Manager
const nylasClientSecret = defineSecret("NYLAS_CLIENT_SECRET");

exports.exchangeCodeForGrant = onRequest({ 
    cors: true,
    region: "us-central1", // Força a região correta
    secrets: [nylasClientSecret] // Adicione esta linha para a função ter acesso ao segredo
}, async (req, res) => {
    // Proteção contra requisições sem corpo (evita crash 503)
    if (!req.body || !req.body.code) {
        return res.status(400).json({ error: "Código não fornecido" });
    }

    const { code } = req.body;

    try {
        console.log("Iniciando troca de código com a Nylas...");
        const response = await axios.post('https://api.us.nylas.com/v3/connect/token', {
            client_id: 'fcb75eb4-9e58-4399-b1cc-270e5647cfcd',
            client_secret: nylasClientSecret.value(), // Acessa o valor do segredo
            grant_type: 'authorization_code',
            code: code,
            redirect_uri: 'https://vortex-a561c.web.app/callback' // Substitua pela URL do seu Firebase Hosting
        });

        // Devolvemos o grant_id para o seu app
        res.json(response.data);
    } catch (error) {
        console.error("Erro Nylas:", error.response?.data || error.message);
        res.status(500).json({ error: error.message, details: error.response?.data });
    }
});

exports.fetchEmails = onRequest({ 
    cors: true,
    region: "us-central1"
}, async (req, res) => {
    if (!req.body || !req.body.grantId || !req.body.accessToken) {
        return res.status(400).json({ error: "Parâmetros grantId ou accessToken ausentes" });
    }

    const { grantId, accessToken, limit, pageToken, q } = req.body;

    try {
        console.log(`Buscando e-mails para a conta: ${grantId}...`);
        
        let url = `https://api.us.nylas.com/v3/grants/me/messages?limit=${limit || 15}`;
        if (pageToken) {
            url += `&page_token=${pageToken}`;
        }
        if (q) {
            url += `&search_query_native=${encodeURIComponent(q)}`;
        }

        const response = await axios.get(url, {
            headers: {
                'Authorization': `Bearer ${accessToken}`,
                'Accept': 'application/json'
            }
        });

        res.json(response.data);
    } catch (error) {
        console.error("Erro ao buscar e-mails no Nylas:", error.response?.data || error.message);
        res.status(500).json({ error: error.message, details: error.response?.data });
    }
});

exports.fetchMessageDetails = onRequest({
    cors: true,
    region: "us-central1"
}, async (req, res) => {
    if (!req.body || !req.body.grantId || !req.body.accessToken || !req.body.messageId) {
        return res.status(400).json({ error: "Parâmetros grantId, accessToken ou messageId ausentes" });
    }

    const { grantId, accessToken, messageId } = req.body;

    try {
        console.log(`Buscando detalhes da mensagem ${messageId}...`);
        const response = await axios.get(`https://api.us.nylas.com/v3/grants/me/messages/${messageId}`, {
            headers: {
                'Authorization': `Bearer ${accessToken}`,
                'Accept': 'application/json'
            }
        });
        res.json(response.data);
    } catch (error) {
        console.error("Erro ao buscar detalhes da mensagem no Nylas:", error.response?.data || error.message);
        res.status(500).json({ error: error.message, details: error.response?.data });
    }
});

exports.sendEmail = onRequest({
    cors: true,
    region: "us-central1"
}, async (req, res) => {
    if (!req.body || !req.body.grantId || !req.body.accessToken || !req.body.emailData) {
        return res.status(400).json({ error: "Parâmetros grantId, accessToken ou emailData ausentes" });
    }

    const { grantId, accessToken, emailData } = req.body;

    try {
        console.log(`Enviando e-mail pela conta ${grantId}...`);
        const response = await axios.post(`https://api.us.nylas.com/v3/grants/me/messages/send`, emailData, {
            headers: {
                'Authorization': `Bearer ${accessToken}`,
                'Content-Type': 'application/json',
                'Accept': 'application/json'
            }
        });
        res.json(response.data);
    } catch (error) {
        console.error("Erro ao enviar e-mail no Nylas:", error.response?.data || error.message);
        res.status(500).json({ error: error.message, details: error.response?.data });
    }
});

exports.updateMessage = onRequest({
    cors: true,
    region: "us-central1"
}, async (req, res) => {
    if (!req.body || !req.body.grantId || !req.body.accessToken || !req.body.messageId || req.body.updateData === undefined) {
        return res.status(400).json({ error: "Parâmetros grantId, accessToken, messageId ou updateData ausentes" });
    }

    const { grantId, accessToken, messageId, updateData } = req.body;

    try {
        console.log(`Atualizando mensagem ${messageId}...`);
        const response = await axios.put(`https://api.us.nylas.com/v3/grants/me/messages/${messageId}`, updateData, {
            headers: {
                'Authorization': `Bearer ${accessToken}`,
                'Content-Type': 'application/json',
                'Accept': 'application/json'
            }
        });
        res.json(response.data);
    } catch (error) {
        console.error("Erro ao atualizar mensagem no Nylas:", error.response?.data || error.message);
        res.status(500).json({ error: error.message, details: error.response?.data });
    }
});

exports.deleteThread = onRequest({
    cors: true,
    region: "us-central1"
}, async (req, res) => {
    if (!req.body || !req.body.grantId || !req.body.accessToken || !req.body.threadId) {
        return res.status(400).json({ error: "Parâmetros grantId, accessToken ou threadId ausentes" });
    }

    const { grantId, accessToken, threadId } = req.body;

    try {
        console.log(`Deletando thread ${threadId}...`);
        const response = await axios.delete(`https://api.us.nylas.com/v3/grants/me/threads/${threadId}`, {
            headers: {
                'Authorization': `Bearer ${accessToken}`,
                'Accept': 'application/json'
            }
        });
        res.json(response.data);
    } catch (error) {
        console.error("Erro ao deletar thread no Nylas:", error.response?.data || error.message);
        res.status(500).json({ error: error.message, details: error.response?.data });
    }
});

exports.deleteGrant = onRequest({
    cors: true,
    region: "us-central1",
    secrets: [nylasClientSecret]
}, async (req, res) => {
    if (!req.body || !req.body.grantId) {
        return res.status(400).json({ error: "Parâmetro grantId ausente" });
    }

    const { grantId } = req.body;

    try {
        console.log(`Deletando grant ${grantId} na Nylas...`);
        const response = await axios.delete(`https://api.us.nylas.com/v3/grants/${grantId}`, {
            headers: {
                'Authorization': `Bearer ${nylasClientSecret.value()}`,
                'Accept': 'application/json'
            }
        });
        res.json({ success: true, data: response.data });
    } catch (error) {
        console.error("Erro ao deletar grant no Nylas:", error.response?.data || error.message);
        res.status(500).json({ error: error.message, details: error.response?.data });
    }
});

exports.downloadAttachment = onRequest({
    cors: true,
    region: "us-central1"
}, async (req, res) => {
    if (!req.body || !req.body.grantId || !req.body.accessToken || !req.body.messageId || !req.body.attachmentId) {
        return res.status(400).json({ error: "Parâmetros ausentes" });
    }

    const { accessToken, messageId, attachmentId } = req.body;

    try {
        console.log(`Baixando anexo ${attachmentId}...`);
        const response = await axios.get(`https://api.us.nylas.com/v3/grants/me/messages/${messageId}/attachments/${attachmentId}/download`, {
            headers: {
                'Authorization': `Bearer ${accessToken}`
            },
            responseType: 'arraybuffer'
        });
        
        const base64Data = Buffer.from(response.data, 'binary').toString('base64');
        res.json({ success: true, base64Data: base64Data, contentType: response.headers['content-type'] });
    } catch (error) {
        console.error("Erro ao baixar anexo no Nylas:", error.message);
        res.status(500).json({ error: error.message });
    }
});