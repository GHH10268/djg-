#!/bin/bash

echo "📦 安装 Node.js 和 PM2..."
sudo apt update
sudo apt install -y curl

# 安装 Node.js 18（可根据需要更换版本）
curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash -
sudo apt install -y nodejs

# 安装 PM2（守护进程）
sudo npm install -g pm2

echo "✅ Node.js 版本：$(node -v)"
echo "✅ npm 版本：$(npm -v)"

echo "📂 创建项目文件夹..."
mkdir -p webhook-bot
cd webhook-bot

echo "📄 创建 address.json..."
cat <<EOF > address.json
[
"0xd31b66ef5e3b01e34f7ba4b01f81a1ba4421745a",
"0xb81e5abdc5ce832e14e7cc10b89f57452d7047ef",
"0x88813e22bca87fd81e16908e9375ea158188141a",
"0x88096139c6ed4371d1b04b12014db12ac677ee4b"
]
EOF

echo "📄 创建 index.js..."
cat <<'EOF' > index.js
import express from 'express';
import axios from 'axios';
import fs from 'fs';

const app = express();
app.use(express.json());

const monitoredAddresses = new Set(
    JSON.parse(fs.readFileSync('./address.json', 'utf8')).map(addr => addr.toLowerCase())
);

const tokenBuys = {};

function warning_new_token(symbol, contract, count) {
    const url = 'https://sctapi.ftqq.com/SCT271609TiQiRcyOI2FonIKmjzk9AjSSD.send'; // 替换为你的 Server酱 key
    const data = {
        title: `🚨 大金狗预警：${symbol}`,
        desp: `代币名称：${symbol}\n合约地址：${contract}\n买入地址数：${count}`
    };

    axios.post(url, data).then(res => {
        console.log(`✅ 已预警 ${symbol}（地址数：${count}）`);
    }).catch(err => {
        console.error('❌ 预警失败：', err.message);
    });
}

app.post('/webhook', (req, res) => {
    const data = req.body;
    const now = Date.now();

    if (data.erc20Transfers) {
        data.erc20Transfers.forEach(transfer => {
            const to = transfer.to.toLowerCase();
            if (monitoredAddresses.has(to)) {
                const symbol = transfer.tokenSymbol || '未知';
                const contract = transfer.contract;

                if (!tokenBuys[symbol]) tokenBuys[symbol] = [];

                tokenBuys[symbol].push({ time: now, addr: to });

                tokenBuys[symbol] = tokenBuys[symbol].filter(t => now - t.time <= 30 * 60 * 1000);

                const uniqueCount = new Set(tokenBuys[symbol].map(t => t.addr)).size;

                if (!tokenBuys[symbol].lastCount || uniqueCount > tokenBuys[symbol].lastCount) {
                    if (uniqueCount >= 3) {
                        warning_new_token(symbol, contract, uniqueCount);
                        tokenBuys[symbol].lastCount = uniqueCount;
                    }
                }
            }
        });
    }

    res.send({ status: 'ok' });
});

const PORT = 3000;
app.listen(PORT, () => {
    console.log(`✅ Webhook 运行中：http://localhost:${PORT}/webhook`);
    console.log("监听的钱包地址：", [...monitoredAddresses]);
});
EOF

echo "📦 初始化 Node 项目..."
npm init -y > /dev/null
npm install express axios

echo "🚀 启动服务 with PM2..."
pm2 start index.js --name webhook-bot --interpreter=node

echo "✅ 部署完成！Webhook 地址：http://your-vps-ip:3000/webhook"
