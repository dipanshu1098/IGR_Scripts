
# Change to the erlang-packages folder
cd erlang-packages
sudo dpkg -i *.deb
cd rabbitmq-packages
sudo dpkg -i *.deb
sudo rabbitmq-plugins enable rabbitmq_management
# Check the status of RabbitMQ
sudo systemctl restart rabbitmq-server


EOF

echo "Script completed. Please follow the instructions to transfer and install the packages."
